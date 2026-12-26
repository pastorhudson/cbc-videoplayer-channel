sub init()
    print "MainScene - init()"

    ' Initialize UI components
    m.background = m.top.findNode("background")
    m.videoPlayer = m.top.findNode("videoPlayer")
    m.homeList = m.top.findNode("videoList")
    m.seriesList = m.top.findNode("seriesList")
    m.videoList = m.homeList
    m.title = m.top.findNode("titleLabel")
    m.description = m.top.findNode("descriptionLabel")
    m.dateLabel = m.top.findNode("dateLabel")
    m.thumbnailPoster = m.top.findNode("thumbnailPoster")

    ' Set up flags for feed loading and deep linking
    m.seriesList.observeField("backRequested", "onSeriesBack")
    m.videoPlayer.observeField("backRequested", "onPlayerBack")
    m.feedLoaded = false
    m.category = m.top.findNode("category")
    m.seriesList.observeField("rowItemFocused", "onItemFocused")
    m.seriesList.observeField("rowItemSelected", "onItemSelected")
    m.videoList.observeField("rowItemFocused", "onItemFocused")
    m.videoList.observeField("rowItemSelected", "onItemSelected")
    m.videoPlayer.observeField("state", "onPlaybackState")

    m.top.observeField("launchArgs", "onLaunchArgsChanged")


    ' Store launch args and set up a flag to track deep linking
    m.launchArgs = m.top.launchArgs
    print "Here's launchArgs"
    print m.launchArgs

    ' Log launch args if available
    if m.launchArgs <> invalid
        print "Launch args in MainScene.init():"
        ' Convert launch args to JSON for clean debugging
        launchArgsJson = FormatJson(m.launchArgs)
        print "Launch args as JSON: " + launchArgsJson
    end if

    ' source/main.brs forwards roInput events to this scene.
    m.top.observeField("inputData", "onSceneInput")

    ' Observe feed changes
    m.top.observeField("feed", "onFeedChanged")

    ' Check if login is required (add your own logic)
    if isLoginRequired() then
        showLoginDialog()
    end if
end sub

' Then add this function
sub onLaunchArgsChanged()
    print "Launch args changed!"
    print m.top.launchArgs

    if m.top.launchArgs <> invalid
        m.launchArgs = m.top.launchArgs

        ' If feed is already loaded, process deep link now
        if m.feedLoaded = true
            processDeepLink(m.launchArgs)
            m.launchArgs = invalid
        end if
    end if
end sub

sub onSceneInput()
    inputData = m.top.inputData
    if inputData = invalid then return
    if m.feedLoaded
        processDeepLink(inputData)
    else
        m.launchArgs = inputData
    end if
end sub

function isLoginRequired() as Boolean
    ' Add your own logic to determine if login is required
    ' For example, check if user credentials are stored
    ' Return true if login is required, false otherwise
    return false ' Default to false for this example
end function

sub showLoginDialog()
    ' Signal that a dialog is about to be displayed
    m.top.signalBeacon("AppDialogInitiate")

    ' Create and show your dialog here
    ' For example:
    ' m.loginDialog = createObject("roSGNode", "Dialog")
    ' m.loginDialog.visible = true
    ' m.loginDialog.observeField("buttonSelected", "onLoginDialogResponse")

    ' Your dialog display code...
end sub

sub onLoginDialogResponse()
    ' Process the dialog response here

    ' Signal that the dialog interaction is complete
    m.top.signalBeacon("AppDialogComplete")

    ' Continue with your application flow
    ' For example:
    ' m.loginDialog.visible = false
    ' loadContent()
end sub

sub onFeedChanged()
    print "MainScene - onFeedChanged called"

    feed = m.top.feed
    if feed <> invalid
        print "Feed is valid - loading content"
        loadContent(feed)

        ' Set a flag to indicate feed is loaded
        m.feedLoaded = true

        ' Process any pending deep links
        if m.launchArgs <> invalid
            print "Processing launch arguments after feed loaded"
            print m.launchArgs
            processDeepLink(m.launchArgs)
            m.launchArgs = invalid
        end if
    else
        print "Feed is invalid in onFeedChanged"
    end if
end sub


function runtimeLabel(video as Object) as String
    if video.content.duration = invalid then return "Play"
    total = int(video.content.duration)
    if total <= 0 then return "Play"
    seconds = right("0" + (total mod 60).toStr(), 2)
    minutes = int(total / 60)
    if minutes < 60 then return minutes.toStr() + ":" + seconds
    hours = int(minutes / 60)
    return hours.toStr() + ":" + right("0" + (minutes mod 60).toStr(), 2) + ":" + seconds
end function

function artwork(video as Object) as String
    if video.thumbnail <> invalid and video.thumbnail <> "" then return video.thumbnail
    return "pkg:/images/cbc-mark.png"
end function

function playable(video as Dynamic) as Boolean
    if video = invalid then return false
    if video.content = invalid then return false
    if video.content.videos = invalid or video.content.videos.count() = 0 then return false
    return video.content.videos[0].url <> invalid and video.content.videos[0].url <> ""
end function

function buildRows(feed as Object) as Object
    featured = []
    messages = []
    services = []
    specials = []
    if feed.liveFeeds <> invalid and feed.liveFeeds.count() > 0
        if playable(feed.liveFeeds[0]) then featured.push(feed.liveFeeds[0])
    end if

    if feed.movies <> invalid
        for each movie in feed.movies
            if playable(movie) and movie.title <> invalid
                name = lcase(movie.title.trim())
                if movie.contentType <> "offline" and name <> "live stream offline"
                    if isMessage(movie)
                        messages.push(movie)
                    else if movie.contentType = "special" or left(name, 11) = "cbc special" or left(name, 13) = "special guest" or name = "christmas eve candlelight"
                        specials.push(movie)
                    else
                        services.push(movie)
                    end if
                end if
            end if
        end for
    end if

    ' Each visible card retains its actual feed record, including featured copies.
    for each group in [services, messages, specials]
        if group.count() > 0 then featured.push(group[0])
    end for
    return [featured, messages, services, specials]
end function

' Roku's feed often encodes the series and week only in the title.
' Keep the first appearance of each series (the archive is newest first).
function collectSeries(feed as Object) as Object
    result = []
    if feed.movies = invalid then return result
    lookup = {}
    pattern = createObject("roRegex", "^(.+?)\s*[-–—:]\s*week\s*([0-9]+)\b", "i")
    for each movie in feed.movies
        if playable(movie) and movie.title <> invalid and movie.contentType <> "offline"
            seriesName = ""
            number = 0
            parts = pattern.match(movie.title)
            if parts.count() >= 3
                seriesName = parts[1].trim()
                number = val(parts[2])
            end if
            if type(movie.series) = "String" or type(movie.series) = "roString"
                if movie.series.trim() <> "" then seriesName = movie.series.trim()
            end if
            if movie.week <> invalid then number = int(val(movie.week.toStr()))
            if seriesName <> "" and number > 0
                key = lcase(seriesName)
                if not lookup.doesExist(key)
                    slug = createObject("roRegex", "[^a-z0-9]+", "").replaceAll(key, "-")
                    entry = {id: "series-" + slug, isCollection: true, title: seriesName, thumbnail: artwork(movie), weeks: [], byWeek: {}}
                    lookup[key] = entry
                    result.push(entry)
                end if
                entry = lookup[key]
                weekKey = number.toStr()
                if not entry.byWeek.doesExist(weekKey)
                    bucket = {number: number, recordings: []}
                    entry.byWeek[weekKey] = bucket
                    entry.weeks.push(bucket)
                end if
                recordings = entry.byWeek[weekKey].recordings
                if isMessage(movie)
                    recordings.unshift(movie)
                else
                    recordings.push(movie)
                end if
            end if
        end if
    end for
    for each entry in result
        entry.weeks.sortBy("number")
        entry.badge = entry.weeks.count().toStr() + " weeks"
        if entry.weeks.count() = 1 then entry.badge = "1 week"
    end for
    return result
end function

function isMessage(movie as Object) as Boolean
    return movie.contentType = "message" or right(lcase(movie.title.trim()), 7) = "message"
end function

sub openCollection(entry as Object, coords as Object)
    m.homePosition = [coords[0], coords[1]]
    m.collection = entry
    m.homeList.visible = false
    m.videoList = m.seriesList
    m.top.backExitsScene = false
    m.rows = []
    root = createObject("roSGNode", "ContentNode")
    for each bucket in entry.weeks
        addShelf(root, "Week " + bucket.number.toStr(), bucket.recordings)
    end for
    m.seriesList.content = root
    m.seriesList.jumpToRowItem = [0, 0]
    m.seriesList.visible = true
    m.seriesList.setFocus(true)
    updateInfoPanel([0, 0])
end sub

sub closeCollection()
    m.collection = invalid
    m.top.backExitsScene = true
    m.rows = m.homeRows
    m.videoList = m.homeList
    m.seriesList.visible = false
    ' Preserve the original cards and scroll position across series visits.
    m.homeList.visible = true
    m.homeList.setFocus(true)
    updateInfoPanel(m.homePosition)
end sub

sub activateCard(coords as Object)
    video = selectedVideo(coords)
    if video = invalid then return
    if video.isCollection = true
        openCollection(video, coords)
    else
        playContentDirectly(video)
    end if
end sub

sub loadContent(feed as Object)
    m.collection = invalid
    m.seriesList.visible = false
    m.videoList = m.homeList
    m.homeList.visible = true
    m.top.backExitsScene = true
    m.liveId = invalid
    if feed.liveFeeds <> invalid and feed.liveFeeds.count() > 0 then m.liveId = feed.liveFeeds[0].id
    groups = buildRows(feed)
    m.latestIds = {}
    if groups[1].count() > 0 then m.latestIds["latest-message"] = groups[1][0].id
    if groups[2].count() > 0 then m.latestIds["latest-service"] = groups[2][0].id
    m.rows = []
    root = createObject("roSGNode", "ContentNode")
    addShelf(root, "Featured", groups[0])
    addShelf(root, "Latest Messages", groups[1])
    addShelf(root, "Recent Worship Services", groups[2])
    addShelf(root, "Sermon Series", collectSeries(feed))
    addShelf(root, "Specials", groups[3])
    m.homeRows = m.rows
    m.videoList.content = root
    if m.rows.count() > 0
        m.videoList.setFocus(true)
        updateInfoPanel([0, 0])
    else
        m.title.text = "Unable to load services"
        m.description.text = "Check your connection and reopen CBC Family."
    end if
    m.top.signalBeacon("AppLaunchComplete")
end sub

function isBroadcast(video as Object) as Boolean
    return m.liveId <> invalid and video.id = m.liveId
end function

sub addShelf(root as Object, heading as String, videos as Object)
    if videos.count() = 0 then return
    shelf = root.createChild("ContentNode")
    shelf.title = heading
    m.rows.push(videos)
    for each video in videos
        card = shelf.createChild("ContentNode")
        card.title = video.title
        card.hdPosterUrl = artwork(video)
        if m.collection <> invalid
            card.title = "Full Service"
            if isMessage(video) then card.title = "Message"
        end if
        if video.isCollection = true
            card.shortDescriptionLine1 = video.badge
        else if isBroadcast(video)
            card.shortDescriptionLine1 = "Live TV"
        else
            card.shortDescriptionLine1 = runtimeLabel(video)
        end if
    end for
end sub

function selectedVideo(coords as Dynamic) as Dynamic
    if coords = invalid or coords.count() <> 2 then return invalid
    if coords[0] < 0 or coords[0] >= m.rows.count() then return invalid
    row = m.rows[coords[0]]
    if coords[1] < 0 or coords[1] >= row.count() then return invalid
    return row[coords[1]]
end function

sub onItemFocused(event as Object)
    if not event.getRoSGNode().isSameNode(m.videoList) then return
    updateInfoPanel(m.videoList.rowItemFocused)
end sub

sub refreshPreview()
    if m.thumbnailPoster = invalid then return
    if m.top.lowMemory
        m.thumbnailPoster.uri = ""
    else if m.previewUrl <> invalid and m.thumbnailPoster.uri <> m.previewUrl
        m.thumbnailPoster.uri = m.previewUrl
    end if
end sub

sub updateInfoPanel(coords as Object)
    video = selectedVideo(coords)
    if video = invalid then return
    m.title.text = video.title
    m.previewUrl = artwork(video)
    refreshPreview()
    m.description.text = "Press OK to play"
    if video.isCollection = true
        m.category.text = "SERMON SERIES"
        m.dateLabel.text = video.badge
        m.description.text = "Press OK to browse by week"
    else if isBroadcast(video)
        m.category.text = "SUNDAY WORSHIP"
        m.dateLabel.text = "Sundays at 10:00 AM ET"
        m.description.text = "Press OK to open the live stream"
    else
        m.category.text = ucase(m.videoList.content.getChild(coords[0]).title)
        if m.collection <> invalid
            m.category.text = m.collection.title + "   /   " + m.category.text
            m.description.text = "OK to play    •    Back to series"
        end if
        m.dateLabel.text = runtimeLabel(video)
        if video.releaseDate <> invalid
            m.dateLabel.text = formatDate(video.releaseDate) + "   •   " + runtimeLabel(video)
        end if
        if video.shortDescription <> invalid and video.shortDescription <> "" and video.shortDescription <> video.title
            m.description.text = video.shortDescription
        end if
    end if
end sub

sub onItemSelected(event as Object)
    if not event.getRoSGNode().isSameNode(m.videoList) then return
    activateCard(m.videoList.rowItemSelected)
end sub

sub onSeriesBack()
    if m.collection <> invalid and not m.videoPlayer.visible then closeCollection()
end sub

sub onPlayerBack()
    if m.videoPlayer.visible then endPlayback()
end sub

sub endPlayback()
    m.top.backExitsScene = (m.collection = invalid)
    m.videoPlayer.visible = false
    m.videoList.setFocus(true)
    m.videoPlayer.control = "stop"
end sub

sub onPlaybackState()
    if not m.videoPlayer.visible then return
    state = m.videoPlayer.state
    if state = "finished" or state = "error"
        endPlayback()
        if state = "error" then m.description.text = "Playback unavailable. Press OK to retry."
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.videoPlayer.visible
        if key <> "back" then return false
        endPlayback()
        return true
    end if
    if key = "back" and m.collection <> invalid
        closeCollection()
        return true
    end if
    if key = "play" and m.feedLoaded
        activateCard(m.videoList.rowItemFocused)
        return true
    end if
    return false
end function

function linkField(data as Object, key as String, aliasKey as String) as String
    value = data[key]
    if value = invalid then value = data[aliasKey]
    if type(value) = "String" or type(value) = "roString" then return value.trim()
    return ""
end function

function resolveLink(kind as String, id as String) as Dynamic
    if id = "" then return invalid
    if kind = "movie" and m.latestIds.doesExist(id) then id = m.latestIds[id]
    if kind = "livefeed" and id = "cbc-live"
        if m.liveId = invalid then return invalid
        id = m.liveId
    end if
    for rowIndex = 0 to m.homeRows.count() - 1
        row = m.homeRows[rowIndex]
        for col = 0 to row.count() - 1
            item = row[col]
            if item.isCollection = true
                if kind = "series" and (item.id = id or id = "current-series")
                    ' Weeks are sorted numerically, with the message first.
                    latest = item.weeks[item.weeks.count() - 1]
                    return {video: latest.recordings[0], coords: [rowIndex, col]}
                else if kind = "episode"
                    for each week in item.weeks
                        for each recording in week.recordings
                            if recording.id = id then return {video: recording, coords: [rowIndex, col]}
                        end for
                    end for
                end if
            else if item.id = id
                broadcast = isBroadcast(item)
                if (broadcast and kind = "livefeed") or (not broadcast and kind = "movie")
                    return {video: item, coords: [rowIndex, col]}
                end if
            end if
        end for
    end for
    return invalid
end function

sub processDeepLink(data as Object)
    if data = invalid or not m.feedLoaded then return
    if not data.doesExist("contentId") and not data.doesExist("content_id") and not data.doesExist("mediaType") and not data.doesExist("media_type") then return
    kind = lcase(linkField(data, "mediaType", "media_type"))
    if kind = "live" then kind = "livefeed"
    target = resolveLink(kind, linkField(data, "contentId", "content_id"))
    if m.videoPlayer.visible then endPlayback()
    if m.collection <> invalid then closeCollection()
    if target = invalid
        m.videoList.setFocus(true)
        return
    end if
    m.videoList.jumpToRowItem = target.coords
    updateInfoPanel(target.coords)
    playContentDirectly(target.video)
end sub

sub playContentDirectly(movie as Object)
    if not playable(movie) then return
    content = createObject("roSGNode", "ContentNode")
    content.streamFormat = "DASH"
    content.title = movie.title
    content.url = movie.content.videos[0].url
    m.videoPlayer.content = content
    m.top.backExitsScene = false
    m.videoPlayer.visible = true
    m.videoPlayer.control = "play"
    m.videoPlayer.setFocus(true)
end sub

function formatDate(dateString as String) as String
    if dateString = invalid or dateString = "" then return ""

    ' Simple string manipulation approach
    ' The date format in your feed appears to be something like:
    ' "2025-03-30T11:32:55-0400"

    ' First check if this is an ISO-like format with a T separator
    tPosition = InStr(1, dateString, "T")
    if tPosition > 0 then
        ' Split the string into date and time parts
        datePart = Left(dateString, tPosition - 1)  ' "2025-03-30"

        ' Get the remaining part which contains time and possibly timezone
        remainder = Right(dateString, Len(dateString) - tPosition)

        ' Find time portion by getting everything until a potential timezone marker
        timePart = remainder
        tzPos = InStr(1, remainder, "-")
        if tzPos = 0 then tzPos = InStr(1, remainder, "+")

        if tzPos > 0 then
            timePart = Left(remainder, tzPos - 1)  ' "11:32:55"
        end if

        ' Format date part
        formattedDate = ""
        if InStr(1, datePart, "-") > 0 then
            ' Parse date in YYYY-MM-DD format
            datePieces = datePart.Split("-")
            if datePieces.Count() >= 3 then
                ' Convert month number to name
                monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
                monthIndex = Val(datePieces[1]) - 1  ' Adjust for 0-based array
                if monthIndex >= 0 and monthIndex < 12 then
                    monthName = monthNames[monthIndex]
                    day = Val(datePieces[2])
                    year = Val(datePieces[0])

                    formattedDate = monthName + " " + day.ToStr() + ", " + year.ToStr()
                end if
            end if
        end if

        ' Format time part
        formattedTime = ""
        if InStr(1, timePart, ":") > 0 then
            ' Parse time in HH:MM:SS format
            timePieces = timePart.Split(":")
            if timePieces.Count() >= 2 then
                hour = Val(timePieces[0])
                minute = Val(timePieces[1])

                ' Convert to 12-hour format
                ampm = "AM"
                if hour >= 12 then
                    ampm = "PM"
                    if hour > 12 then hour = hour - 12
                end if
                if hour = 0 then hour = 12

                ' Format with leading zero for minutes if needed
                minuteStr = minute.ToStr()
                if minute < 10 then minuteStr = "0" + minuteStr

                formattedTime = hour.ToStr() + ":" + minuteStr + " " + ampm
            end if
        end if

        ' Combine date and time if both were successfully formatted
        if formattedDate <> "" and formattedTime <> "" then
            return formattedDate + " at " + formattedTime
        else if formattedDate <> "" then
            return formattedDate
        end if
    end if

    ' If we couldn't parse the date, just return the original
    return dateString
end function
