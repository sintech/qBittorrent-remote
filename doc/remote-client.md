# Native remote frontend — first preview

This experimental frontend targets qBittorrent **5.2.x and 5.3.x** Web API servers
(protocol fixtures include 5.2.4 / API 2.15.1 and 5.3.0 and 5.3.1 / API 2.16.2). It uses the unchanged upstream
`src/gui/mainwindow.ui` and `src/gui/properties/propertieswidget.ui`, together
with the actual upstream widget classes and theme system. It does not embed
a browser and does not start a local BitTorrent session.

## Build and run

Install CMake, a C++20 compiler and Qt 6.6+ with Core, Network, Widgets and Svg.
No libtorrent, Boost or local qBittorrent profile is required for this target.

```sh
cmake -S src/remote -B build-remote -DREMOTE_TESTING=ON
cmake --build build-remote --config Release
ctest --test-dir build-remote -C Release --output-on-failure
```

Run `build-remote/qbittorrent-remote` on Linux, or
`build-remote/Release/qbittorrent-remote.exe` with a Visual Studio generator.
The root build also accepts `-DREMOTE_ONLY=ON`.
The **Remote frontend preview** Actions workflow builds and tests only Windows x64,
then uploads the portable preview and an NSIS installer as separate artifacts.
The installer includes the x64 Visual C++ runtime DLLs alongside Qt. It installs
for the current user, offers Start menu and desktop shortcuts, and supports
silent installation with `/S`. Updating and uninstalling preserve profiles and
settings. Close the client before updating or uninstalling.

To launch at Windows sign-in, enable **Start qBittorrent Remote on Windows
start up** in the installer or under **Options > Desktop**. The setting applies
to the current Windows user. **Start minimized** and **Connect to the last
selected profile on startup** control what happens after launch.

After merging the release changes into `master`, set `src/remote/VERSION.txt`
to the next version and push a matching numeric tag, such as `0.1.2`. The
workflow builds and tests that tagged commit, then creates a draft GitHub release
with the Windows x64 setup EXE and portable ZIP. Add the release notes and
publish from GitHub Releases. Rerunning the workflow preserves the description
and any assets already attached to the draft.

Use **Tools > Connection profiles** to add a named server, its Web UI URL
(including a reverse-proxy prefix), username/password or API key, and folder
mappings. **Save** stores changes; **Save and connect** connects the selected
profile. **File > Connect to Server** selects a saved profile and remembers the
last selection. The last selected profile connects automatically on launch; if it no
longer exists, the profile chooser opens. Earlier previews' address/username migrate
into an editable profile; their secrets were never stored and must be entered once.

Profiles and mappings are kept in the client's local QSettings configuration
(the current user's registry on Windows), separate from the local qBittorrent
client. Passwords/API keys are stored only in an encrypted Windows DPAPI blob.
They are readable by the Windows account that encrypted them. An unreadable blob
is retained during unrelated edits, and the editor requests new credentials.
The non-Windows development target does not fall back to plaintext secret storage.
Cancel discards the editor's drafts. Invalid edits do not replace saved profiles.

Each profile has its own **remote folder → local folder** table, for example:

| Remote folder | Local folder |
| --- | --- |
| `/srv/downloads` | `D:\Downloads` |
| `/srv/downloads/video` | `\\nas\video` |

The longest matching remote folder wins; matches respect path-component
boundaries. Linux remote paths are case-sensitive; Windows drive/UNC remote paths
are case-insensitive. Use an absolute local drive path or accessible UNC share.
Mappings change only local open operations, never paths sent to the server.

Double-click a file/folder in **Content**, or press Enter, to open its mapped local
counterpart with the default Windows application. The API content path is used
to account for a separate incomplete-download storage directory. The torrent context menu's
original **Open destination folder** action opens the mapped content directory
(or a file's parent). Missing mappings or local files produce an explanatory
message. Editing an active profile's mappings applies immediately. Changing its
connection details disconnects until reconnect; deleting the active profile also
disconnects it. Files are accessed through the local filesystem/share.

## Opening from Explorer and browsers

The Windows EXE accepts one or more local `.torrent` paths, `file:` URLs,
magnet links and HTTP(S) torrent URLs. Paths with spaces and Unicode are supported.
For example: `qbittorrent-remote.exe -- "C:\Downloads\example.torrent"`.
Drag torrent files onto the client window to add them through the same flow.

Only one remote client runs per Windows user/configuration directory, using
qBittorrent's original `ApplicationInstanceManager` and `QtLocalPeer`. Another
launch forwards its sources to the running client and brings its window forward.
If disconnected, file activation requests the last selected profile or the profile
chooser even when automatic startup connection is disabled. Sources wait in memory
until connection; each opens the original add dialog in order. Cancel skips that
source; the standard “never show again” preference still applies. Connection resets
retain pending sources; uploads are never automatically replayed.

The Windows installer offers to register qBittorrent Remote for `.torrent` files
and magnet links. For the portable build, use **Open .torrent files and magnet
links with this client** in **Options > Desktop**. This registers the current EXE
and opens Windows default-app settings. Select qBittorrent Remote for `.torrent`
and `MAGNET` there. Register again after moving the portable EXE.

A browser's downloaded `.torrent` opens via the file association. Clicking a
magnet link uses the protocol association (the browser may ask for confirmation).
HTTP torrent links still download normally in the browser; opening that download
hands the file to the client. No browser extension or download interception is used.
Close older previews once before testing this first single-instance build; they
did not listen for forwarded activations.

## Implemented

- Remote controller inherits the real `MainWindow`; the form, toolbar icons,
  filter `LineEdit` and transfer splitter layout are initialized in `src/gui` by
  the same methods used by the local client.
- The actual `TransferListWidget` and `TransferListDelegate` render the torrent
  list. Its original column defaults, size hints, header menu and progress painter
  are used. API values are adapted to native model roles (including `TorrentState`
  and percentage values); state strings, icons and colors come from the original
  `TransferListModel` presentation helpers, not a duplicate implementation.
- The actual `PropertiesWidget`, `PeerListWidget`, `TrackerListWidget` and
  `TorrentContentWidget` are instantiated. The original property form is compiled
  directly without replacing promoted widgets or generating a modified UI file.
- Original `TransferListFiltersWidget`, `StatusFilterWidget` (all fourteen rows),
  category/tag filter widgets and `BaseFilterWidget` provide sidebar presentation.
  Remote code binds filter models and counts; there is no custom filter-list view.
- The original `StatusBar` formats a backend-independent session snapshot.
  `UIThemeManager` and its native theme sources provide icons/colors/styles.
  The platform style default is shared with local preferences: **Fusion on Windows**.
  Free-space display follows the original default (hidden).
- Russian localization reuses the upstream catalog when Qt LinguistTools is
  installed (included by the Windows workflow). The system language is used by
  default; Options > Interface selects System/English/Russian for the next launch.
- All 38 upstream torrent-list columns, populated from Web API data when present.
- Incremental `/sync/maindata` polling, preserving existing row indexes and
  selections; full snapshots remove obsolete fields and rows on reconnect.
- Independent status, category, tag and tracker filters with counts, plus
  case-insensitive torrent-name/server-path search. Category and tag presentation
  uses the original models/proxies, including icons, indentation, special rows,
  natural sorting and nested categories.
- Start, stop, force start, recheck, reannounce, queue-position commands.
- Add local `.torrent` files or magnet/HTTP(S) URLs. URL entry uses the original
  `DownloadFromURLDialog`, including clipboard handling and duplicate removal.
  Both routes then use the actual `AddNewTorrentDialog` and unchanged upstream
  `addnewtorrentdialog.ui`, with server defaults loaded through `/app/preferences`.
  Save/incomplete paths are literal **server** paths; local browsing, validation and
  filesystem completion are disabled for these fields. There is no second path prompt.
  Category, tags, start/stop condition, content layout, skip checking, queue-top,
  sequential and first/last-piece choices are sent to the server. Local torrent
  metadata (v1/v2) provides the file list; file priorities are applied after a
  successful upload because multipart `torrents/add` does not accept priorities.
  Such uploads remain stopped until all priority updates succeed, then start only
  if requested. A failed update leaves the torrent stopped without replaying writes.
  Magnet/HTTP URL metadata is obtained by the server after acceptance.
  Options > Adding torrents controls whether this dialog is shown. There is no
  menu checkbox; the original “never show again” checkbox remains in the addition
  dialog and changes the same setting after acceptance.
- Remove torrents; server content deletion is unchecked by default and requires
  the original `DeletionConfirmationDialog`.
- Original General property layout with the actual upstream downloaded-pieces
  and availability bars, stretched across the original layout.
- Shared native Trackers/Peers/Content presentation: original column order,
  numeric/natural sorting, tracker endpoints, content progress delegate and
  file icons. Rows, selections and expanded folders survive polling. These
  tables use the same context-menu factories as the local backend: tracker
  add/edit/remove/reannounce, peer add/copy/ban, HTTP source add/edit/remove/copy,
  and content opening/renaming/priorities. Main-table menus include native
  categories/tags, management mode, queue, copy and export submenus; sidebar
  menus manage categories/tags/trackers and visible torrents. Tracker editing
  uses the real `TrackerEntriesDialog`. Its API limitation is displayed in the
  dialog: existing tiers are preserved, and tier reordering is unavailable.
- Original SpeedWidget/SpeedPlotView with all seven time ranges. History starts
  at connection and survives torrent selection. The API exposes payload upload/
  download rates; unavailable overhead/DHT/tracker series are disabled. Switching
  servers clears history. The 5.2.4 API supplies current rates and cumulative
  counters, not historical graph samples from before client connection.
- Tools > Server Web UI opens the connected server's Web UI in the
  default browser, preserving any reverse-proxy prefix. Use the gear icon there
  for server settings: the stock 5.2.4 Web UI has no standalone settings URL.
  The browser uses its own login/session; client passwords, API keys and cookies
  are not passed in the URL. The action is disabled until connected.
- Options (toolbar/menu/Alt+O) opens client-local settings, available offline:
  A single scrollable page groups Interface (language, Qt widget style, system/light/dark palette on Qt 6.8+,
  optional .qbtheme), Adding torrents, Transfer list (double-click action,
  alternating rows, removal confirmation) and Desktop (last-profile auto-connect,
  minimized startup, always-on-top and notification-area behavior).
  Appearance/language changes require a restart; behavior changes apply on Save.
  Cancel discards drafts. Closing to the notification area requires an available,
  visible tray icon; Exit always exits. Window geometry is saved when moved,
  resized or hidden, and tray/activation restoration preserves the normal rectangle
  and maximized/fullscreen state instead of forcing a normal window. Disabling removal confirmation never
  deletes the downloaded server files.
- Column widths, order, sorting and visible-column choices persist for the main
  table and property tables. The internal peers IP column is never exposed,
  including when restoring older settings. Content widths survive torrent changes.
- Clicking the active lower-panel tab collapses the panel to its tab bar using
  the original splitter logic; clicking a tab restores its previous height.
  The collapsed state survives restart. The add-torrent dialog also retains its
  size, splitter and column widths/order when accepted or cancelled.
- Connection state, session transfer rates and server free space.
- API-key/password authentication, reverse proxy prefixes, request timeouts,
  manual reconnect and exponential retry for interrupted reads. Redirects are
  rejected, TLS certificate verification uses Qt defaults.
- Mutations are never replayed automatically. If a response is lost, inspect
  refreshed server state before retrying the action.

## Explicit first-preview limitations

UI policy: reuse the canonical widgets and their shared initialization in
`src/gui`. Do not add remote copies of forms, painters, style sheets, sizing rules
or visual widget implementations. `src/remote` is the API/data/command adapter;
its profile editor and client-only settings dialog are remote-specific additions.
Native session-controller sections are excluded from the API-only target; shared
view code is still compiled from the same source files. The local torrent engine
is never instantiated. Full functionality parity is not claimed.

Server settings, RSS, torrent creation, session pause and statistics
remain unported. Options opens client settings; Tools > Server Web UI opens server settings.
Renaming files before adding a torrent and fetching magnet metadata before
acceptance are unavailable. Rename and priority commands are available in
Content after addition; tracker tier reordering and server-directory browsing
are not exposed by this adapter. Connect to Server is in the File menu;
Tools > Server Web UI opens server settings via the browser Web UI.
The remote profile does not import the local client's appearance preferences.
The original theme loader is available through the separate remote profile
(`remote/theme` for a qbtheme path, `remote/style` for a Qt style) and through
Options > Interface. New remote-specific prompts include Russian translations.
Mapped local opening is supported; server directory browsing and file transfer
through the Web API remain unported.
No remote server shutdown command is sent when closing the client.

The automated tests use an injected `QNetworkAccessManager` with scripted Qt
network replies. They cover protocol requests and asynchronous behavior without
requiring access to a live server. Live-server verification and native Windows
verification must be reported separately from these tests.


## Search and execution log

The main tabs use the original `HidableTabWidget`: Transfers, Search and Execution
Log. View > Search Engine and View > Log > Show toggle their visibility; these
choices persist locally. Alt+1, Alt+2 and Alt+4 switch to the same tabs as upstream.
Transfer filtering hides when another main tab is selected.

Search uses the unchanged `searchwidget.ui`, the actual `SearchJobWidget` source,
unchanged `searchjobwidget.ui` and actual `SearchSortModel`. Its size/seeder/name
filters, result sorting, column menu, copy actions and description-page actions
are the original implementations. The controller sends queries/categories/plugin
selection to the server, retrieves result pages with offsets, and supports Stop
and closing individual/all result tabs. Python and search plugins run only on the
server; no Python installation is required on Windows.

Search plugins opens the original `pluginselectdialog.ui` with a server adapter
for listing, enabling/disabling, uninstalling, updating and installing from an
HTTP(S) plugin URL. The source URL must be accessible to the server. Local `.py`
upload is not supported by the API. Installation/update completion and failures
are reported in the server execution log. Search jobs/results are not persisted
across client restarts; IDs are never reused across a connection/profile reset.

The original **Open download window** command opens the original add dialog for
magnet and HTTP(S) links, fetching server defaults and preserving server paths.
Explicit Open download window overrides Never show again for that activation;
Cancel does not add a torrent. HTTP(S) links are submitted as URLs on acceptance.
A plugin that needs its own special download handler may not work through this
URL route. **Download** and default non-magnet activation instead use
`POST /search/downloadTorrent`, executing the plugin's handler on the server with
server defaults. This endpoint adds directly and cannot return a `.torrent` for
client-side pre-add editing. Magnet activation uses the regular addition flow.

Execution Log is the actual `ExecutionLogWidget` with its unchanged form,
`LogMessageModel`, `LogPeerModel`, `LogFilterModel` and `LogListView` delegate. The
server supplies General and Blocked IPs records, timestamps, severity and reasons.
Updates use separate `last_known_id` cursors; the native bounded view retains up
to 20,000 messages. The native Copy/Clear menus and severity filters are retained.
Clear affects the client view, not server logs, and cleared old records do not
reappear on the next incremental poll. Connection changes/full synchronization
reset cursors and reload available server logs. Polling pauses when the log tab is
not visible. As with upstream, only records still retained on the server are
available; this is not a disk log reader.

## API compatibility

One binary handles both supported server families. Authentication queries
`/app/version` and `/app/webapiVersion` before synchronization. It accepts 5.2.x
and 5.3.x with Web API major 2, minimum 2.15.1; malformed versions, unsupported
server families and another API major are rejected with a diagnostic. This
identifies the supported protocol family, not a guarantee of all future changes.

| Upstream source contract | Web API | Validation |
| --- | --- | --- |
| 5.2.4 | 2.15.1 | Source review and network/widget fixtures |
| 5.3.0, 5.3.1 | 2.16.2 | Source comparison and network/widget fixtures |

Sources compared: upstream pinned 5.2.4 commit
`a1e4649cb8ae581925acc161dbab5cbc6584c542` and `release-5.3.0`, including search,
log, sync, torrent serialization and HTTP method requirements. Search results and
log records retain the same fields. Extra 5.3 fields are ignored; absent optional
fields such as publication dates remain empty. All mutations use POST, including
`search/downloadTorrent`, which 5.3 explicitly requires. Successful empty 200/204
responses are accepted for writes. Sync revision deltas/full snapshots use the
existing adapter. The 5.3.1 login and upload fixtures exercise empty successful
login responses, the `seedMode` parameter, and applying file priorities to the
torrent ID returned by the server before starting a transfer.
No local live 5.3 server was launched; fixtures and source
comparison do not replace a check against a user's real deployment.


Search result titles returned with URL escaping (for example `%20` or UTF-8
`%D0...`) are decoded once before reaching the original result model. Already
readable Unicode, literal plus signs and malformed escapes are preserved; invalid
UTF-8 is not replaced with broken text. Download and description URLs are kept
unchanged. Name filtering and copying use the decoded title.


The approved orange R-badge icon is now the Remote application's icon: the Windows
EXE resource (ID 101), application/dialog/window icon and tray icon use it. The
original qBittorrent resources are unchanged. The source remains
`doc/assets/remote-icon.svg`. The committed multi-resolution ICO (16–256 px) is
`src/remote/assets/qbittorrent-remote.ico`. The document icon (ID 102) is unchanged.
