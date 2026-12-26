' Handle Back at the focused control before it reaches the Scene.
function onKeyEvent(key as String, press as Boolean) as Boolean
    if key <> "back" or not m.top.handleBack then return false
    if press then m.top.backRequested = true
    return true
end function
