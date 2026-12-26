sub main(args as Object)
    print "################"
    print "Start of Channel"
    print "################"

    ' Print launch arguments for debugging
    print "Launch args:"

    if args <> invalid
        print "Args is VALID"

        ' Convert args to JSON for clean debugging
        argsJson = FormatJson(args)
        print "Args as JSON: " + argsJson
    end if

    screen = CreateObject("roSGScreen")
    m.port = CreateObject("roMessagePort")
    screen.setMessagePort(m.port)

    ' Create input object for deep linking
    input = CreateObject("roInput")
    input.SetMessagePort(m.port)

    scene = screen.CreateScene("MainScene")


    ' Pass launch arguments to scene
    if args <> invalid
        print "Passing launch args to scene"
        scene.launchArgs = args
    end if

    monitor = CreateObject("roAppMemoryMonitor")
    device = CreateObject("roDeviceInfo")
    appPressure = false
    devicePressure = false
    device.SetMessagePort(m.port)
    device.EnableLowGeneralMemoryEvent(true)
    if monitor <> invalid
        monitor.SetMessagePort(m.port)
        monitor.EnableMemoryWarningEvent(true)
        limits = monitor.GetChannelMemoryLimit()
        if limits <> invalid then print "Foreground memory limit: "; limits.maxForegroundMemory
        appPressure = memoryIsTight(monitor)
        scene.lowMemory = appPressure
    end if

    ' Create URL transfer object
    ut = CreateObject("roURLTransfer")
    ut.SetPort(m.port)
    ut.SetURL("https://roku.cbcfamily.church/rokufeed")
    ut.SetCertificatesFile("common:/certs/ca-bundle.crt")

    print "Fetching feed from https://roku.cbcfamily.church/rokufeed"

    if ut.AsyncGetToString() then
        feedReceived = false
        screen.show()

        while true
            msg = wait(100, m.port)
            msgType = type(msg)

            if msgType = "roAppMemoryNotificationEvent"
                appPressure = memoryIsTight(monitor)
                scene.lowMemory = appPressure or devicePressure
            else if msgType = "roDeviceInfoEvent"
                info = msg.GetInfo()
                if info.generalMemoryLevel <> invalid
                    level = lcase(info.generalMemoryLevel)
                    devicePressure = (level = "low" or level = "critical")
                    if monitor <> invalid then appPressure = memoryIsTight(monitor)
                    scene.lowMemory = appPressure or devicePressure
                end if
            else if msgType = "roInputEvent" then
                info = msg.GetInfo()
                print "Received input event: "; info

                if info <> invalid and type(info) = "roAssociativeArray" then
                    print "Input info received:"
                    ' Convert info to JSON for clean debugging
                    infoJson = FormatJson(info)
                    print "Input info as JSON: " + infoJson

                    ' Check if this is a deep link and pass to scene
                    scene.inputData = info
                end if
            else if msgType = "roUrlEvent" and not feedReceived
                code = msg.GetResponseCode()
                print "Response received with code: "; code

                if code = 200
                    feedString = msg.GetString()
                    feed = ParseJson(feedString)

                    if feed <> invalid
                        print "Feed parsed successfully - sending to scene"
                        scene.feed = feed
                        feedString = invalid
                        feed = invalid
                        feedReceived = true
                        print "Feed loaded successfully - any pending deep links will now be processed"
                    else
                        scene.feed = {}
                    end if
                else
                    scene.feed = {}
                    ' We might want to retry the feed fetch here
                    print "Consider implementing retry logic for feed fetching"
                end if
            else if msgType = "roSGScreenEvent"
                if msg.isScreenClosed()
                    print "Exiting channel"
                    return
                end if
            end if
        end while
    end if
end sub

function memoryIsTight(monitor as Object) as Boolean
    usage = monitor.GetMemoryLimitPercent()
    availableKB = monitor.GetChannelAvailableMemory()
    return usage >= 80 or (availableKB > 0 and availableKB < 4096)
end function

function getDeepLinkArgs() as Object
    ' This function is intentionally simplified to avoid compatibility issues
    ' For the test script, launch args will be captured by the InputTask component instead

    ' Return empty to avoid any startup errors
    return invalid
end function

function parseQueryParams(queryString as String) as Object
    params = CreateObject("roAssociativeArray")

    ' Remove any leading ? if present
    if Left(queryString, 1) = "?"
        queryString = Right(queryString, Len(queryString) - 1)
    end if

    ' Split by & to get parameter pairs
    pairs = queryString.Split("&")
    for each pair in pairs
        ' Split pair by = to get key and value
        keyValue = pair.Split("=")
        if keyValue.Count() = 2
            params[keyValue[0]] = keyValue[1]
        end if
    end for

    return params
end function
