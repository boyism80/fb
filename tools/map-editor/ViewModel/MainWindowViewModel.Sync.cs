using System.IO;
using System.Windows;
using System.Windows.Data;
using System.Windows.Threading;
using MapEditor.Edit;
using MapEditor.Format;
using MapEditor.Table;

namespace MapEditor.ViewModel
{
    public partial class MainWindowViewModel
    {
        private readonly List<FileSystemWatcher> _watchers = new List<FileSystemWatcher>();
        private Dictionary<int, (DateTime Map, DateTime Block)> _fileTimes;
        private DispatcherTimer _syncTimer;
        private Task _syncing;
        private int _namesRevision;
        private string _syncError;

        private void WatchFiles()
        {
            _fileTimes = ReadFileTimes(Settings.MapDirectory);
            _namesRevision = _spawns.Revision;
            _syncTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(400) };
            _syncTimer.Tick += (s, e) =>
            {
                _syncTimer.Stop();
                _ = SyncFiles();
            };
            Watch(Settings.MapDirectory, "*.map", "*.block");
            Watch(Settings.TableDirectory, "*.xlsx");
        }

        private void Watch(string directory, params string[] filters)
        {
            if (Directory.Exists(directory) == false)
            {
                return;
            }

            var dispatcher = Dispatcher.CurrentDispatcher;
            void Schedule() => dispatcher.BeginInvoke(() => _syncTimer.Start());
            var watcher = new FileSystemWatcher(directory) { InternalBufferSize = 65536 };
            foreach (var filter in filters)
            {
                watcher.Filters.Add(filter);
            }

            watcher.Changed += (s, e) => Schedule();
            watcher.Created += (s, e) => Schedule();
            watcher.Deleted += (s, e) => Schedule();
            watcher.Renamed += (s, e) => Schedule();
            watcher.Error += (s, e) => Schedule();
            watcher.EnableRaisingEvents = true;
            _watchers.Add(watcher);
        }

        private static Dictionary<int, (DateTime Map, DateTime Block)> ReadFileTimes(string directory)
        {
            var times = new Dictionary<int, (DateTime Map, DateTime Block)>();
            if (Directory.Exists(directory) == false)
            {
                return times;
            }

            var blocks = new Dictionary<int, DateTime>();
            foreach (var file in new DirectoryInfo(directory).EnumerateFiles())
            {
                if (int.TryParse(Path.GetFileNameWithoutExtension(file.Name), out var id) == false)
                {
                    continue;
                }

                if (file.Extension == ".map")
                {
                    times[id] = (file.LastWriteTimeUtc, default);
                }
                else if (file.Extension == ".block")
                {
                    blocks[id] = file.LastWriteTimeUtc;
                }
            }

            foreach (var (id, time) in blocks)
            {
                if (times.TryGetValue(id, out var map))
                {
                    times[id] = (map.Map, time);
                }
            }
            return times;
        }

        public async Task SyncFiles()
        {
            while (_syncing != null)
            {
                await _syncing;
            }

            if (_fileTimes == null)
            {
                return;
            }

            var done = new TaskCompletionSource();
            _syncing = done.Task;
            var error = _syncError;
            _syncError = null;
            try
            {
                await TrySync(SyncTables);
                await TrySync(SyncDoors);
                await TrySync(SyncMaps);
                foreach (var document in OpenDocuments.ToList())
                {
                    await TrySync(() =>
                    {
                        SyncDocument(document, DocumentParts.None);
                        return Task.CompletedTask;
                    });
                }

                if (error != null && _syncError == null && StatusText == error)
                {
                    StatusText = "바뀐 파일을 다시 읽었습니다.";
                }
            }
            finally
            {
                _syncing = null;
                done.SetResult();
            }
        }

        private async Task TrySync(Func<Task> sync)
        {
            try
            {
                await sync();
            }
            catch (Exception e)
            {
                _syncError = $"바뀐 파일을 읽지 못했습니다: {e.Message}";
                StatusText = _syncError;
            }
        }

        private async Task SyncTables()
        {
            var paths = _spawns.ChangedPaths();
            if (paths.Count > 0)
            {
                var opened = await Task.WhenAll(paths.Select(path => Task.Run(() => TableBook.Open(path))));
                var books = opened.Where(book => book.Changed == false).ToList();
                if (books.Count < opened.Length)
                {
                    _syncTimer.Start();
                }

                if (books.Count > 0)
                {
                    _spawns = _spawns.With(books);
                }
            }

            if (_namesRevision != _spawns.Revision)
            {
                _namesRevision = _spawns.Revision;
                RefreshNames();
            }
        }

        private async Task SyncDoors()
        {
            if (DoorTableDirty == false && DoorTable.Changed)
            {
                var path = DoorTable.Path;
                var doors = await Task.Run(() => DoorTable.Read(path));
                if (DoorTableDirty == false)
                {
                    UseDoorTable(doors);
                    DoorDefinitionsChanged();
                    DoorTableDirty = false;
                }
            }
        }

        private void RefreshNames()
        {
            OnPropertyChanged(nameof(NpcChoices));
            OnPropertyChanged(nameof(MobChoices));
            OnPropertyChanged(nameof(MapChoices));
            for (int i = 0; i < Maps.Count; i++)
            {
                var name = _spawns.MapNames.Find(Maps[i].Id);
                if (Maps[i].Name == name)
                {
                    continue;
                }

                var selected = SelectedMap == Maps[i];
                Maps[i] = new MapEntry { Id = Maps[i].Id, Name = name };
                if (selected)
                {
                    SelectedMap = Maps[i];
                }
            }

            foreach (var document in OpenDocuments)
            {
                document.Name = _spawns.MapNames.Find(document.Id);
                foreach (var npc in document.Npcs)
                {
                    npc.Info = _spawns.NpcNames.Entry(npc.Npc);
                }
                foreach (var mob in document.Mobs)
                {
                    mob.Info = _spawns.MobNames.Entry(mob.Mob);
                }
                foreach (var warp in document.Warps)
                {
                    warp.DestName = warp.DestMap is int id ? _spawns.MapNames.Find(id) : "";
                }
            }
        }

        private async Task SyncMaps()
        {
            var directory = Settings.MapDirectory;
            var before = _fileTimes;
            var (times, changed) = await Task.Run(() =>
            {
                var current = ReadFileTimes(directory);
                var maps = new Dictionary<int, ServerMap>();
                foreach (var id in current.Where(t => before.TryGetValue(t.Key, out var old) == false || old != t.Value).Select(t => t.Key).ToList())
                {
                    try
                    {
                        maps[id] = ServerMap.Read(MapPath(directory, id));
                    }
                    catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException)
                    {
                        current.Remove(id);
                    }
                }
                return (current, maps);
            });

            var removed = before.Keys.Where(id => times.ContainsKey(id) == false && File.Exists(MapPath(directory, id)) == false).ToList();
            _fileTimes = times;
            foreach (var (id, map) in changed)
            {
                if (File.Exists(MapPath(directory, id)) == false)
                {
                    continue;
                }

                MapCorpus.Update(directory, id, map);
                if (Maps.Any(m => m.Id == id) == false)
                {
                    Maps.Insert(Maps.TakeWhile(m => m.Id < id).Count(), new MapEntry { Id = id, Name = _spawns.MapNames.Find(id) });
                }
            }

            foreach (var id in removed)
            {
                MapCorpus.Update(directory, id, null);
                var entry = Maps.FirstOrDefault(m => m.Id == id);
                if (entry != null)
                {
                    Maps.Remove(entry);
                }

                var document = OpenDocuments.FirstOrDefault(d => d.Id == id);
                if (document?.Dirty == false)
                {
                    CloseDocument(document);
                }
            }

            if (changed.Count > 0 || removed.Count > 0)
            {
                ScheduleDoorReferences();
            }
        }

        private static string MapPath(string directory, int id) => Path.Combine(directory, $"{id:000000}.map");

        private static byte[] ReadBytes(string path) => File.Exists(path) ? File.ReadAllBytes(path) : Array.Empty<byte>();

        private static DocumentSource ReadSource(string directory, SpawnTable spawns, int id)
        {
            var map = MapPath(directory, id);
            return new DocumentSource
            {
                Map = ReadBytes(map),
                Block = ReadBytes(Path.ChangeExtension(map, ".block")),
                Npcs = spawns.NpcRows(id),
                Mobs = spawns.MobRows(id),
                Warps = spawns.WarpRows(id),
            };
        }

        private void SyncDocument(MapDocument document, DocumentParts discard)
        {
            if (File.Exists(MapPath(Settings.MapDirectory, document.Id)) == false)
            {
                document.Conflicted = true;
                return;
            }

            var source = ReadSource(Settings.MapDirectory, _spawns, document.Id);
            var stale = document.StaleParts(source);
            if ((stale | discard) == DocumentParts.None)
            {
                document.Conflicted = false;
                return;
            }

            var map = ServerMap.Parse(source.Map);
            if (stale.HasFlag(DocumentParts.Cells) && (map.Width != document.Width || map.Height != document.Height))
            {
                if ((document.DirtyParts & ~discard) != DocumentParts.None)
                {
                    document.Conflicted = true;
                }
                else
                {
                    ReplaceDocument(document, source);
                }

                return;
            }

            var reload = (stale & ~document.DirtyParts) | discard;
            var conflicted = (stale & ~reload) != DocumentParts.None;
            if (reload == DocumentParts.None && document.Conflicted)
            {
                return;
            }

            document.Reload(source, reload, map, _spawns.ReadNpc(document.Id), _spawns.ReadMob(document.Id), _spawns.ReadWarp(document.Id));
            document.Conflicted = conflicted;
            StatusText = document.Conflicted
                ? $"{document.Id:000000} {document.Name}: 파일이 편집기 밖에서 바뀌었지만, 저장하지 않은 변경이 있어 그대로 두었습니다."
                : $"{document.Id:000000} {document.Name}: 바뀐 파일을 다시 읽었습니다.";
            OnPropertyChanged(nameof(Document));
        }

        private void ReplaceDocument(MapDocument old, DocumentSource source)
        {
            var document = MapDocument.Open(source, old.Id, old.Name);
            AttachSpawns(document, _spawns.ReadNpc(old.Id), _spawns.ReadMob(old.Id), _spawns.ReadWarp(old.Id));
            var active = old == Document;
            document.Zoom = active ? Zoom : old.Zoom;
            document.ViewCenter = active ? ViewCenter : old.ViewCenter;
            OpenDocuments.Insert(OpenDocuments.IndexOf(old) + 1, document);
            if (active)
            {
                Activate(document);
            }

            OpenDocuments.Remove(old);
            StatusText = $"{document.Title}: 바뀐 파일을 다시 읽었습니다.";
        }

        public void ReloadFromFile(MapDocument document)
        {
            SyncDocument(document, document.DirtyParts);
        }

        private bool ConfirmOverwrite(MapDocument document, bool ask)
        {
            var dirty = document.DirtyParts;
            if (dirty.HasFlag(DocumentParts.Npcs))
            {
                _spawns.ReopenNpc();
            }

            if (dirty.HasFlag(DocumentParts.Mobs))
            {
                _spawns.ReopenMob();
            }

            if (dirty.HasFlag(DocumentParts.Warps))
            {
                _spawns.ReopenMap();
            }

            var overwritten = document.StaleParts(ReadSource(Settings.MapDirectory, _spawns, document.Id)) & dirty;
            if (overwritten == DocumentParts.None)
            {
                return true;
            }

            var answer = ask
                ? MessageBox.Show($"{document.Title}\n\n이 맵의 파일이 편집기 밖에서 바뀌었습니다. 지금 편집한 내용으로 덮어쓸까요?\n\n" +
                                  "예: 덮어씀\n아니요: 편집한 내용을 버리고 바뀐 파일을 다시 읽음\n취소: 그대로 둠",
                                  "맵 에디터", MessageBoxButton.YesNoCancel, MessageBoxImage.Warning, MessageBoxResult.Cancel)
                : MessageBoxResult.Cancel;
            if (answer == MessageBoxResult.Yes)
            {
                return true;
            }

            if (answer == MessageBoxResult.No)
            {
                SyncDocument(document, overwritten);
            }
            else
            {
                document.Conflicted = true;
                StatusText = $"{document.Id:000000} {document.Name}: 파일이 편집기 밖에서 바뀌어 저장하지 않았습니다.";
            }
            return false;
        }

        private void UseDoorTable(DoorTable doors)
        {
            SelectedDoorModel = null;
            SelectedDoorPair = null;
            DoorTable = doors;
            foreach (var pair in DoorTable.Pairs)
            {
                pair.PropertyChanged += (s, e) => DoorDefinitionsChanged();
            }

            foreach (var model in DoorTable.Doors)
            {
                model.PropertyChanged += (s, e) => DoorDefinitionsChanged();
            }

            DoorModelsView = new ListCollectionView(DoorTable.Doors)
            {
                Filter = item => OnlyMapDoors == false || (Document?.Doors.Any(d => d.Model == item) ?? false),
            };
        }
    }
}
