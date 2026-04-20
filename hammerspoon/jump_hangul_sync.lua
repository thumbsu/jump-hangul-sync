local application = hs.application
local applicationWatcher = hs.application.watcher
local canvas = hs.canvas
local eventtap = hs.eventtap
local eventTypes = eventtap.event.types
local image = hs.image
local keycodes = hs.keycodes
local menubar = hs.menubar
local styledtext = hs.styledtext
local timer = hs.timer

local M = {}

local DEFAULT_CONFIG = {
  jumpBundleIDs = {
    ["com.p5sys.jump.mac.viewer"] = true,
  },
  inputSources = {
    english = "com.apple.keylayout.ABC",
    korean = "com.apple.inputmethod.Korean.2SetKorean",
  },
  toggleTrigger = {
    mode = "capslock",
    key = "f18",
    keyCode = nil,
    modifiers = {},
  },
  forceHotkeys = {
    english = { { "ctrl", "alt", "cmd" }, "1" },
    korean = { { "ctrl", "alt", "cmd" }, "2" },
    toggle = { { "ctrl", "alt", "cmd" }, "0" },
  },
  menuBarIconPath = os.getenv("HOME") .. "/.hammerspoon/assets/rabbit-runner-16.png",
  settleDelay = 0.02,
  debounceSeconds = 0.15,
  showMenuBar = true,
  debug = false,
}

local state = {
  config = nil,
  menu = nil,
  inputWatcher = nil,
  appWatcher = nil,
  keyTap = nil,
  hotkeys = {},
  lastTriggerAt = 0,
  predictedRemoteSourceID = nil,
}

local function deepCopy(value)
  if type(value) ~= "table" then
    return value
  end

  local copy = {}
  for key, nestedValue in pairs(value) do
    copy[key] = deepCopy(nestedValue)
  end
  return copy
end

local function mergeTables(base, overrides)
  local merged = deepCopy(base)
  if type(overrides) ~= "table" then
    return merged
  end

  for key, value in pairs(overrides) do
    if type(value) == "table" and type(merged[key]) == "table" then
      merged[key] = mergeTables(merged[key], value)
    else
      merged[key] = value
    end
  end

  return merged
end

local function log(message)
  if state.config and state.config.debug then
    hs.printf("[jump-hangul-sync] %s", message)
  end
end

local function isJumpFrontmost()
  local frontmost = application.frontmostApplication()
  if not frontmost then
    return false
  end

  return state.config.jumpBundleIDs[frontmost:bundleID()] == true
end

local function currentSourceID()
  return keycodes.currentSourceID()
end

local function sourceLabel(sourceID)
  if sourceID == state.config.inputSources.korean then
    return "한"
  end
  if sourceID == state.config.inputSources.english then
    return "A"
  end
  return "?"
end

local function sourceName(sourceID)
  if sourceID == state.config.inputSources.korean then
    return "Korean"
  end
  if sourceID == state.config.inputSources.english then
    return "English"
  end
  return "Unknown"
end

local function oppositeSourceID(sourceID)
  if sourceID == state.config.inputSources.korean then
    return state.config.inputSources.english
  end

  return state.config.inputSources.korean
end

local function ensurePredictedRemoteSource()
  if not state.predictedRemoteSourceID then
    state.predictedRemoteSourceID = currentSourceID()
  end

  return state.predictedRemoteSourceID
end

local function isSynced()
  return currentSourceID() == ensurePredictedRemoteSource()
end

local function statusSummary()
  if isSynced() then
    return "In step"
  end

  return "Needs recovery"
end

local function menuPalette(jumpFrontmost, synced)
  if not jumpFrontmost then
    return {
      border = { white = 0.68, alpha = 1 },
      fill = { white = 0.16, alpha = 0.92 },
      divider = { white = 0.52, alpha = 1 },
      text = { white = 1, alpha = 1 },
      badge = { white = 0.45, alpha = 1 },
    }
  end

  if synced then
    return {
      border = { red = 0.19, green = 0.78, blue = 0.44, alpha = 1 },
      fill = { red = 0.08, green = 0.14, blue = 0.10, alpha = 0.95 },
      divider = { red = 0.19, green = 0.78, blue = 0.44, alpha = 0.7 },
      text = { white = 1, alpha = 1 },
      badge = { red = 0.19, green = 0.78, blue = 0.44, alpha = 1 },
    }
  end

  return {
    border = { red = 0.96, green = 0.66, blue = 0.17, alpha = 1 },
    fill = { red = 0.16, green = 0.12, blue = 0.07, alpha = 0.95 },
    divider = { red = 0.96, green = 0.66, blue = 0.17, alpha = 0.7 },
    text = { white = 1, alpha = 1 },
    badge = { red = 0.96, green = 0.66, blue = 0.17, alpha = 1 },
  }
end

local function menuTitle(text, emphasis)
  return styledtext.new(text, {
    font = {
      name = emphasis and "SF Pro Text Semibold" or "SF Pro Text",
      size = emphasis and 13 or 12,
    },
    color = emphasis and { white = 0.15, alpha = 1 } or { white = 0.35, alpha = 1 },
  })
end

local function statusDot(color)
  local dot = canvas.new({ x = 0, y = 0, w = 12, h = 12 })
  dot[1] = {
    action = "fill",
    type = "circle",
    fillColor = color,
    strokeColor = { white = 1, alpha = 0.35 },
    strokeWidth = 0.5,
    frame = { x = 1, y = 1, w = 10, h = 10 },
  }
  return dot:imageFromCanvas()
end

local function sourceBadge(sourceID)
  local isKorean = sourceID == state.config.inputSources.korean
  local badge = canvas.new({ x = 0, y = 0, w = 28, h = 16 })
  badge[1] = {
    action = "fill",
    type = "rectangle",
    roundedRectRadii = { xRadius = 5, yRadius = 5 },
    fillColor = isKorean and { red = 0.15, green = 0.76, blue = 0.95, alpha = 1 } or { red = 0.16, green = 0.34, blue = 0.44, alpha = 1 },
    frame = { x = 1, y = 1, w = 26, h = 14 },
  }
  badge[2] = {
    type = "text",
    text = sourceLabel(sourceID),
    textSize = 10,
    textColor = { white = 1, alpha = 1 },
    textAlignment = "center",
    frame = { x = 0, y = 1, w = 28, h = 14 },
  }
  return badge:imageFromCanvas()
end

local function titleColor(jumpFrontmost, synced)
  if not jumpFrontmost then
    return { red = 0.42, green = 0.69, blue = 0.79, alpha = 1 }
  end
  if not synced then
    return { red = 0.10, green = 0.56, blue = 0.76, alpha = 1 }
  end
  return { red = 0.15, green = 0.76, blue = 0.95, alpha = 1 }
end

local function menuBarTitle(localLabel, remoteLabel, jumpFrontmost, synced)
  return styledtext.new(string.format("%s·%s", localLabel, remoteLabel), {
    font = {
      name = "SF Pro Text Semibold",
      size = 12,
    },
    color = titleColor(jumpFrontmost, synced),
  })
end

local function menuBarIcon()
  local icon = image.imageFromPath(state.config.menuBarIconPath)
  if not icon then
    return nil
  end

  icon:setSize({ w = 16, h = 16 })
  icon:template(false)
  return icon
end

local function setLocalSource(sourceID)
  if not sourceID then
    return false
  end

  local changed = keycodes.currentSourceID(sourceID)
  if changed then
    log(string.format("Switched local source to %s", sourceID))
  else
    log(string.format("Failed to switch local source to %s", sourceID))
  end
  return changed
end

local function updateMenu()
  if not state.menu then
    return
  end

  local localSourceID = currentSourceID()
  local predictedRemoteSourceID = ensurePredictedRemoteSource()
  local jumpFrontmost = isJumpFrontmost()
  local synced = localSourceID == predictedRemoteSourceID

  state.menu:setIcon(menuBarIcon(), false)
  state.menu:setTitle(menuBarTitle(
    sourceLabel(localSourceID),
    sourceLabel(predictedRemoteSourceID),
    jumpFrontmost,
    synced
  ))
  state.menu:setTooltip(string.format(
    "Jump Hangul Sync\nJump Desktop: %s\nSync: %s\nLocal: %s\nExpected remote: %s",
    jumpFrontmost and "Active" or "Idle",
    synced and "In step" or "Needs recovery",
    localSourceID or "unknown",
    predictedRemoteSourceID or "unknown"
  ))

  local palette = menuPalette(jumpFrontmost, synced)
  local localName = sourceName(localSourceID)
  local remoteName = sourceName(predictedRemoteSourceID)

  state.menu:setMenu({
    {
      title = menuTitle("Jump Hangul Sync", true),
      disabled = true,
    },
    {
      title = menuTitle(jumpFrontmost and "Jump Desktop active" or "Waiting outside Jump Desktop", false),
      disabled = true,
      image = statusDot(palette.badge),
    },
    {
      title = menuTitle(synced and "Local and expected remote are aligned" or "Local and expected remote may be mismatched", false),
      disabled = true,
      image = statusDot(synced and { red = 0.19, green = 0.78, blue = 0.44, alpha = 1 } or { red = 0.96, green = 0.66, blue = 0.17, alpha = 1 }),
    },
    {
      title = string.format("Local: %s", localName),
      disabled = true,
      image = sourceBadge(localSourceID),
    },
    {
      title = string.format("Expected remote: %s", remoteName),
      disabled = true,
      image = sourceBadge(predictedRemoteSourceID),
    },
    { title = "-" },
    {
      title = "Sync Both To",
      menu = {
        {
          title = "English",
          checked = predictedRemoteSourceID == state.config.inputSources.english and localSourceID == state.config.inputSources.english,
          image = sourceBadge(state.config.inputSources.english),
          fn = function()
            M.forceEnglish()
          end,
        },
        {
          title = "Korean",
          checked = predictedRemoteSourceID == state.config.inputSources.korean and localSourceID == state.config.inputSources.korean,
          image = sourceBadge(state.config.inputSources.korean),
          fn = function()
            M.forceKorean()
          end,
        },
      },
    },
    {
      title = "Recovery",
      menu = {
        {
          title = "Flip local only",
          fn = function()
            M.toggleLocal()
          end,
        },
        {
          title = "Trust current local as synced",
          fn = function()
            M.assumeSyncedFromLocal()
          end,
        },
      },
    },
    {
      title = "Diagnostics",
      menu = {
        {
          title = string.format("Local ID: %s", localSourceID or "unknown"),
          disabled = true,
        },
        {
          title = string.format("Expected remote ID: %s", predictedRemoteSourceID or "unknown"),
          disabled = true,
        },
        { title = "-" },
        {
          title = "Reload Hammerspoon config",
          fn = function()
            hs.reload()
          end,
        },
        {
          title = "Print enabled input sources",
          fn = function()
            M.printEnabledInputSources()
          end,
        },
      },
    },
  })
end

local function setPredictedRemoteSource(sourceID)
  state.predictedRemoteSourceID = sourceID
  updateMenu()
end

local function shouldDebounce()
  local now = timer.secondsSinceEpoch()
  local elapsed = now - state.lastTriggerAt
  if elapsed < state.config.debounceSeconds then
    return true
  end
  state.lastTriggerAt = now
  return false
end

local function scheduleLocalToggle()
  if shouldDebounce() then
    return
  end

  local nextSourceID = oppositeSourceID(ensurePredictedRemoteSource())
  setPredictedRemoteSource(nextSourceID)

  timer.doAfter(state.config.settleDelay, function()
    setLocalSource(nextSourceID)
    updateMenu()
  end)
end

local function normalizedFlags(flags)
  local names = {}
  for _, name in ipairs({ "cmd", "ctrl", "alt", "shift", "fn" }) do
    if flags[name] then
      names[name] = true
    end
  end
  return names
end

local function matchesConfiguredModifiers(flags)
  local actual = normalizedFlags(flags)
  local expected = {}

  for _, modifier in ipairs(state.config.toggleTrigger.modifiers or {}) do
    expected[modifier] = true
  end

  for _, modifier in ipairs({ "cmd", "ctrl", "alt", "shift", "fn" }) do
    if actual[modifier] ~= expected[modifier] then
      return false
    end
  end

  return true
end

local function configuredTriggerKeyCode()
  if state.config.toggleTrigger.keyCode then
    return state.config.toggleTrigger.keyCode
  end

  if state.config.toggleTrigger.key then
    return keycodes.map[state.config.toggleTrigger.key]
  end

  return nil
end

function M.forceEnglish()
  setPredictedRemoteSource(state.config.inputSources.english)
  local changed = setLocalSource(state.config.inputSources.english)
  updateMenu()
  return changed
end

function M.forceKorean()
  setPredictedRemoteSource(state.config.inputSources.korean)
  local changed = setLocalSource(state.config.inputSources.korean)
  updateMenu()
  return changed
end

function M.toggleLocal()
  local targetSourceID = oppositeSourceID(currentSourceID())
  local changed = setLocalSource(targetSourceID)
  updateMenu()
  return changed
end

function M.assumeSyncedFromLocal()
  setPredictedRemoteSource(currentSourceID())
  return true
end

function M.printEnabledInputSources()
  hs.printf("[jump-hangul-sync] layouts:")
  local layouts = keycodes.layouts()
  local layoutIDs = keycodes.layouts(true)
  for index, name in ipairs(layouts) do
    hs.printf("  %s -> %s", name, layoutIDs[index])
  end

  hs.printf("[jump-hangul-sync] input methods:")
  local methods = keycodes.methods()
  local methodIDs = keycodes.methods(true)
  for index, name in ipairs(methods) do
    hs.printf("  %s -> %s", name, methodIDs[index])
  end
end

local function startInputWatcher()
  keycodes.inputSourceChanged(function()
    if not isJumpFrontmost() then
      state.predictedRemoteSourceID = currentSourceID()
    end
    updateMenu()
  end)
  state.inputWatcher = true
end

local function stopInputWatcher()
  if state.inputWatcher then
    keycodes.inputSourceChanged(nil)
    state.inputWatcher = nil
  end
end

local function startAppWatcher()
  state.appWatcher = applicationWatcher.new(function(_, eventName)
    if eventName == applicationWatcher.activated
      or eventName == applicationWatcher.deactivated
      or eventName == applicationWatcher.hidden
      or eventName == applicationWatcher.unhidden then
      updateMenu()
    end
  end)
  state.appWatcher:start()
end

local function stopAppWatcher()
  if state.appWatcher then
    state.appWatcher:stop()
    state.appWatcher = nil
  end
end

local function startMenu()
  if not state.config.showMenuBar then
    return
  end

  state.menu = menubar.new()
  updateMenu()
end

local function stopMenu()
  if state.menu then
    state.menu:delete()
    state.menu = nil
  end
end

local function startForceHotkeys()
  local hotkey = hs.hotkey
  if not hotkey then
    return
  end

  local bindings = {
    english = function()
      M.forceEnglish()
    end,
    korean = function()
      M.forceKorean()
    end,
    toggle = function()
      M.toggleLocal()
    end,
  }

  for name, action in pairs(bindings) do
    local spec = state.config.forceHotkeys[name]
    if spec then
      state.hotkeys[#state.hotkeys + 1] = hotkey.bind(spec[1], spec[2], action)
    end
  end
end

local function stopForceHotkeys()
  for _, hotkey in ipairs(state.hotkeys) do
    hotkey:delete()
  end
  state.hotkeys = {}
end

local function startCapsLockTap()
  local capsLockKeyCode = keycodes.map.capslock
  state.keyTap = eventtap.new({ eventTypes.flagsChanged }, function(event)
    if event:getKeyCode() ~= capsLockKeyCode then
      return false
    end

    if not isJumpFrontmost() then
      return false
    end

    scheduleLocalToggle()
    return false
  end):start()
end

local function startKeyDownTap()
  local triggerKeyCode = configuredTriggerKeyCode()
  assert(triggerKeyCode, "toggleTrigger.key or toggleTrigger.keyCode must resolve to a key code")

  state.keyTap = eventtap.new({ eventTypes.keyDown }, function(event)
    if event:getKeyCode() ~= triggerKeyCode then
      return false
    end

    if not isJumpFrontmost() then
      return false
    end

    if not matchesConfiguredModifiers(event:getFlags()) then
      return false
    end

    scheduleLocalToggle()
    return false
  end):start()
end

local function startKeyTap()
  local mode = state.config.toggleTrigger.mode
  if mode == "capslock" then
    startCapsLockTap()
    return
  end

  if mode == "keyDown" then
    startKeyDownTap()
    return
  end

  error(string.format("Unsupported toggleTrigger.mode: %s", tostring(mode)))
end

local function stopKeyTap()
  if state.keyTap then
    state.keyTap:stop()
    state.keyTap = nil
  end
end

function M.stop()
  stopKeyTap()
  stopInputWatcher()
  stopAppWatcher()
  stopForceHotkeys()
  stopMenu()
end

function M.status()
  return {
    jumpFrontmost = isJumpFrontmost(),
    synced = isSynced(),
    localSourceID = currentSourceID(),
    predictedRemoteSourceID = ensurePredictedRemoteSource(),
  }
end

function M.start(config)
  M.stop()
  state.config = mergeTables(DEFAULT_CONFIG, config or {})
  state.predictedRemoteSourceID = currentSourceID()

  startInputWatcher()
  startAppWatcher()
  startForceHotkeys()
  startMenu()
  startKeyTap()
  updateMenu()

  log("started")
  return M
end

return M
