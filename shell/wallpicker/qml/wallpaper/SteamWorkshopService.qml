import Quickshell
import Quickshell.Io
import QtQuick
import ".."
import "../services"
QtObject {
  id: swService

  required property string weDir
  property string query: ""
  property string sorting: "trend"
  property int trendDays: 7
  property string requiredTag: ""
  property string requiredResolution: ""
  property string requiredType: "Video"
  property bool nsfwEnabled: false
  readonly property var _nsfwTags: ["Mature", "Questionable", "NSFW", "Partial Nudity", "Nudity", "Gore"]
  property var excludedTags: nsfwEnabled ? [] : _nsfwTags
  property int currentPage: 1
  property int lastPage: 1
  property string apiKey: ""
  property int numPerPage: 24

  property var results: []
  property bool loading: false
  property string errorText: ""
  property bool hasMore: currentPage < lastPage
  property bool daemonBrowserAvailable: false

  property var downloadStatus: ({})
  property var downloadProgress: ({})
  property string activeDownloadId: ""
  property string activeDownloadMessage: ""
  property int downloadQueueLength: 0
  property bool authPaused: false
  property int authFailedCount: 0
  property var localWorkshopIds: ({})

  readonly property int _appId: 431960

  signal resultsUpdated()
  signal downloadFinished(string workshopId)

  readonly property string _requestFilePath: Config.cacheDir + "/wallpaper/steam-dl-request"
  property var _requestWriter: FileView { id: requestWriter }

  function downloadWorkshop(workshopId, fileSize) {
    if (!workshopId) {
      console.log("[SteamWorkshopService] downloadWorkshop blocked: no workshopId")
      return
    }
    var safeId = workshopId.toString().replace(/[^0-9]/g, "")
    if (!safeId) return
    var sz = parseInt(fileSize) || 0
    console.log("[SteamWorkshopService] requesting download " + safeId + " size=" + sz)

    var updated = Object.assign({}, downloadStatus)
    updated[safeId] = "queued"
    downloadStatus = updated
    downloadQueueLength = downloadQueueLength + 1
    requestWriter.path = _requestFilePath
    requestWriter.setText(safeId + "\n" + sz)
    DaemonClient.call("steam.download", {"id": safeId}, function(resp) {
      if (resp && resp.error)
        console.log("[SteamWorkshopService] download request failed: " + resp.error)
    })
  }

  function retryDownloads() {
    DaemonClient.call("steam.retry", {}, function(resp) {
      if (resp && resp.error)
        console.log("[SteamWorkshopService] retry failed: " + resp.error)
    })
  }

  readonly property string _statusFilePath: Config.cacheDir + "/wallpaper/steam-dl-status.json"

  property var _statusFileView: FileView {
    path: swService._statusFilePath
    watchChanges: true
    onLoaded: swService._parseStatusFile()
    onFileChanged: { reload(); swService._parseStatusFile() }
  }

  property string _statusRaw: ""

  function refreshDownloadStatus() {
    if (_statusFileView.path)
      _statusFileView.reload()
  }

  function _parseStatusFile() {
    swService._statusRaw = _statusFileView.text() || ""
    if (!swService._statusRaw) return
    try {
      var obj = JSON.parse(swService._statusRaw)
      var newStatus = {}
      var newProgress = {}
      var downloads = obj.downloads || {}
      var ids = Object.keys(downloads)
      for (var i = 0; i < ids.length; i++) {
        var id = ids[i]
        newStatus[id] = downloads[id].status || ""
        newProgress[id] = downloads[id].progress || 0
        if (downloads[id].status === "done" && !localWorkshopIds[id]) {
          var loc = Object.assign({}, localWorkshopIds)
          loc[id] = true
          localWorkshopIds = loc
          downloadFinished(id)
        }
      }
      downloadStatus = newStatus
      downloadProgress = newProgress
      activeDownloadId = obj.activeId || ""
      activeDownloadMessage = obj.activeMessage || ""
      downloadQueueLength = obj.queueLength || 0
      authPaused = obj.authPaused || false
      authFailedCount = obj.authFailedCount || 0
    } catch (e) {
    }
  }

  function scanLocalDirs() {
    _localScanOutput = ""
    if (!weDir) return
    _localScanProc.running = true
  }

  property string _localScanOutput: ""
  property var _localScanProc: Process {
    command: ["find", swService.weDir, "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-printf", "%f\n"]
    stdout: SplitParser {
      onRead: data => { swService._localScanOutput += data + "\n" }
    }
    onExited: function(exitCode, exitStatus) {
      var ids = {}
      var lines = swService._localScanOutput.split("\n")
      for (var i = 0; i < lines.length; i++) {
        var id = lines[i].trim()
        if (id && /^\d+$/.test(id)) ids[id] = true
      }
      swService.localWorkshopIds = ids
    }
  }

  Component.onCompleted: {
    DaemonClient.call("steam.browser_status", {}, function(result, err) {
      if (!err && result && result.available === true) {
        swService.daemonBrowserAvailable = true
      }
    })
  }


  // A new first-page search while one is in flight (filter/sort/query changed)
  // used to be dropped, leaving the old or empty grid. Now it supersedes: the
  // in-flight answer is discarded and the search runs again when it lands.
  property bool _restart: false
  function _superseded() {
    if (!_restart) return false
    _restart = false
    loading = false
    Qt.callLater(function() { swService.search(1) })
    return true
  }

  function search(page) {
    if (loading) {
      if ((page || 1) !== 1) return
      _restart = true
      results = []
      currentPage = 1
      errorText = ""
      resultsUpdated()
      return
    }
    _restart = false
    currentPage = page || 1
    loading = true
    errorText = ""
    if (currentPage === 1) {
      results = []
      resultsUpdated()
      // the last answer for these filters shows at once; the fresh one replaces it
      var cached = _cachedPage()
      if (cached) {
        results = cached.items
        lastPage = cached.lastPage
        resultsUpdated()
        _requestThumbs(cached.items)
      }
    }

    if (Config.steamBackend === "steam") {
      var sortKey = sorting === "trend" ? "trend"
                  : sorting === "new" ? "recent"
                  : sorting === "toprated" ? "votes"
                  : sorting === "popular" ? "subs"
                  : sorting === "favorited" ? "favorites"
                  : "trend"

      var required = []
      if (requiredType) required.push(requiredType)
      if (requiredTag) required.push(requiredTag)
      if (requiredResolution) required.push(requiredResolution)

      var params = {
        page: currentPage,
        query: query,
        sort: sortKey,
        required_tags: required,
        excluded_tags: excludedTags,
        match_any_required: false
      }
      if (sortKey === "trend") params.trend_days = trendDays

      DaemonClient.call("steam.search", params, function(result, err) {
        if (swService._superseded()) return
        swService.loading = false
        if (err || !result || !result.items) {
          swService.errorText = (err && err.message) ? ("Workshop browse failed: " + err.message) : "Workshop browse failed"
          swService.resultsUpdated()
          return
        }
        var mapped = result.items.map(function(it) {
          return {
            id: it.id || "",
            title: it.title || "Untitled",
            description: (it.description || "").substring(0, 120),
            previewUrl: it.preview_url || "",
            subscriptions: it.subscriptions || 0,
            favorited: it.favorites || 0,
            fileSize: it.file_size || 0,
            tags: it.tags || [],
            creator: it.creator || ""
          }
        })
        swService.lastPage = mapped.length >= swService.numPerPage ? swService.currentPage + 1 : swService.currentPage
        swService._gotPage(mapped)
      })
      return
    }

    if (!apiKey) {
      loading = false
      errorText = "Workshop browsing needs Steam to be running, OR a Steam API key. Open Steam, OR set a key in Settings → Steam → API key. (Downloads work without either if you already have a Workshop ID.)"
      resultsUpdated()
      return
    }
    _searchOutput = ""
    _searchProcess.command = ["curl", "-sSL", "--globoff", _buildUrl()]
    _searchProcess.running = true
  }

  function loadMore() {
    if (loading || !hasMore) return
    search(currentPage + 1)
  }

  function clearCache() {
    results = []
    currentPage = 1
    lastPage = 1
    errorText = ""
  }

  function nextPage() {
    loadMore()
  }
  function prevPage() {
  }

  function _buildUrl() {
    var url = "https://api.steampowered.com/IPublishedFileService/QueryFiles/v1/?"
    var params = []
    params.push("key=" + encodeURIComponent(apiKey))
    params.push("appid=" + _appId)
    params.push("return_previews=true")
    params.push("return_tags=true")
    params.push("return_metadata=true")
    params.push("numperpage=" + numPerPage)
    params.push("page=" + currentPage)

    var queryType = 3
    if (sorting === "trend") queryType = 3
    else if (sorting === "new") queryType = 1
    else if (sorting === "toprated") queryType = 0
    else if (sorting === "popular") queryType = 9
    else if (sorting === "favorited") queryType = 11

    if (query) queryType = 12
    params.push("query_type=" + queryType)

    if (sorting === "trend" && !query)
      params.push("days=" + trendDays)

    if (query) params.push("search_text=" + encodeURIComponent(query))
    var tagIdx = 0
    if (requiredType) { params.push("requiredtags[" + tagIdx + "]=" + encodeURIComponent(requiredType)); tagIdx++ }
    if (requiredTag) { params.push("requiredtags[" + tagIdx + "]=" + encodeURIComponent(requiredTag)); tagIdx++ }
    if (requiredResolution) { params.push("requiredtags[" + tagIdx + "]=" + encodeURIComponent(requiredResolution)); tagIdx++ }

    for (var e = 0; e < excludedTags.length; e++) {
      params.push("excludedtags[" + e + "]=" + encodeURIComponent(excludedTags[e]))
    }

    return url + params.join("&")
  }

  property string _searchOutput: ""

  property var _searchProcess: Process {
    command: ["curl", "-fsSL", "about:blank"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: data => { swService._searchOutput += data }
    }
    onRunningChanged: {
      if (running) swService._searchOutput = ""
    }
    onExited: function(exitCode, exitStatus) {
      if (swService._superseded()) return
      swService.loading = false
      if (exitCode !== 0) {
        swService.errorText = "Network error (curl exit " + exitCode + ")"
        swService.resultsUpdated()
        return
      }
      try {
        var json = JSON.parse(swService._searchOutput)
        var response = json.response || {}
        var total = response.total || 0
        var items = response.publishedfiledetails || []

        var newItems = items.map(function(item) {
          var previewUrl = item.preview_url || ""
          if (item.previews && item.previews.length > 0) {
            for (var p = 0; p < item.previews.length; p++) {
              if (item.previews[p].url) {
                previewUrl = item.previews[p].url
                break
              }
            }
          }

          var tags = []
          if (item.tags) {
            for (var t = 0; t < item.tags.length; t++) {
              if (item.tags[t].display_name) tags.push(item.tags[t].display_name)
              else if (item.tags[t].tag) tags.push(item.tags[t].tag)
            }
          }

          return {
            id: item.publishedfileid || "",
            title: item.title || "Untitled",
            description: (item.short_description || item.file_description || "").substring(0, 120),
            previewUrl: previewUrl,
            subscriptions: item.subscriptions || 0,
            favorited: item.favorited || 0,
            fileSize: item.file_size ? parseInt(item.file_size) : 0,
            tags: tags,
            creator: item.creator || ""
          }
        })

        swService.lastPage = Math.max(1, Math.ceil(total / swService.numPerPage))
        swService.errorText = ""
        swService._gotPage(newItems)
      } catch (e) {
        swService.errorText = "Parse error: " + e.message
        swService.resultsUpdated()
      }
      swService.scanLocalDirs()
    }
  }

  // A fresh page: page 1 replaces whatever (cached) page was showing and is kept on disk.
  function _gotPage(items) {
    if (currentPage === 1) {
      results = items
      _storePage(items)
    } else {
      results = results.concat(items)
    }
    resultsUpdated()
    _requestThumbs(items)
  }

  // ── first page per filter set, kept on disk ──
  // The picker starts fresh on every open, so without this each open waited for Steam first.
  property string _pageCachePath: Config.cacheDir + "/wallpaper/steam-browse.json"
  property var _pageCache: null
  property var _pageCacheFile: FileView { path: swService._pageCachePath; blockLoading: true }

  function _pageKey() {
    return JSON.stringify([Config.steamBackend, query, sorting, trendDays, requiredType, requiredTag,
                           requiredResolution, nsfwEnabled])
  }
  function _loadPageCache() {
    if (_pageCache) return _pageCache
    try { _pageCache = JSON.parse(_pageCacheFile.text() || "{}") } catch (e) { _pageCache = {} }
    if (typeof _pageCache !== "object" || !_pageCache) _pageCache = {}
    return _pageCache
  }
  function _cachedPage() {
    var e = _loadPageCache()[_pageKey()]
    return (e && e.items && e.items.length) ? e : null
  }
  function _storePage(items) {
    if (!items.length) return
    var cache = _loadPageCache()
    cache[_pageKey()] = { items: items, lastPage: lastPage, ts: Date.now() }
    var keys = Object.keys(cache).sort(function(a, b) { return cache[b].ts - cache[a].ts })
    for (var i = 12; i < keys.length; i++) delete cache[keys[i]]
    _pageCacheFile.setText(JSON.stringify(cache))
  }

  // ── thumbnails: first frame, 480 px, on disk (scripts/steam-thumbs) ──
  // Previews are full-size JPEGs and ~1 MB animated GIFs; the grid shows the small copy.
  property var thumbs: ({})          // previewUrl -> local path ("" = could not be made)
  property bool _thumbsOff: false    // helper missing or gone: load the previews directly
  property var _thumbsPending: ({})
  property string _thumbsQueued: ""

  // Image source for a preview: the local thumbnail, "" while it is being made.
  function thumbSource(url) {
    if (!url) return ""
    var p = thumbs[url]
    if (p) return "file://" + p
    if (p === "" || _thumbsOff) return url
    return ""
  }

  function _requestThumbs(items) {
    if (_thumbsOff) return
    var lines = ""
    for (var i = 0; i < items.length; i++) {
      var u = items[i].previewUrl
      if (u && thumbs[u] === undefined) lines += u + "\n"
    }
    if (!lines) return
    if (_thumbProc.running) _thumbProc.write(lines)
    else { _thumbsQueued += lines; _thumbProc.running = true }
  }

  function _thumbReady(line) {
    var tab = line.indexOf("\t")
    if (tab < 0) return
    _thumbsPending[line.substring(0, tab)] = line.substring(tab + 1)
    Qt.callLater(_commitThumbs)
  }
  function _commitThumbs() {
    var keys = Object.keys(_thumbsPending)
    if (!keys.length) return
    var next = Object.assign({}, thumbs)
    for (var i = 0; i < keys.length; i++) next[keys[i]] = _thumbsPending[keys[i]]
    _thumbsPending = ({})
    thumbs = next
  }

  property var _thumbProc: Process {
    command: [Config.installDir + "/scripts/steam-thumbs", Config.cacheDir + "/wallpaper/steam-thumbs"]
    stdinEnabled: true
    stdout: SplitParser { onRead: data => swService._thumbReady(data) }
    onStarted: {
      if (swService._thumbsQueued) swService._thumbProc.write(swService._thumbsQueued)
      swService._thumbsQueued = ""
    }
    onExited: function(exitCode, exitStatus) {
      console.log("[SteamWorkshopService] steam-thumbs exited (" + exitCode + "), loading previews directly")
      swService._thumbsOff = true
    }
  }
}
