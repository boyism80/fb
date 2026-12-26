using System.Text.RegularExpressions;
using NPOI.SS.UserModel;
using NPOI.XSSF.UserModel;
using PropertyChanged;

namespace MapEditor.Table
{
    public class NpcSpawn : Entity
    {
        public static readonly string[] Directions = { "TOP", "RIGHT", "BOTTOM", "LEFT" };

        public int Npc { get; set; }

        /// <summary>
        /// npc sheet row of Npc; null when the id is not in npc.xlsx.
        /// </summary>
        public NameEntry Info { get; set; }
        public string Name => Info?.Name ?? "";
        public int X { get; set; }
        public int Y { get; set; }
        public string Direction { get; set; } = "BOTTOM";

        /// <summary>
        /// Server DIRECTION order: TOP 0, RIGHT 1, BOTTOM 2, LEFT 3.
        /// </summary>
        public int DirectionIndex => Math.Max(0, Array.IndexOf(Directions, Direction?.ToUpperInvariant()));
    }

    public class MobSpawn : Entity
    {
        public int Mob { get; set; }

        /// <summary>
        /// mob sheet row of Mob; null when the id is not in mob.xlsx.
        /// </summary>
        public NameEntry Info { get; set; }
        public string Name => Info?.Name ?? "";
        public int BeginX { get; set; }
        public int BeginY { get; set; }
        public int EndX { get; set; }
        public int EndY { get; set; }
        public int Count { get; set; } = 1;
        public string Rezen { get; set; } = "00:05:00";
        public string Condition { get; set; } = "";

        public int Left => Math.Min(BeginX, EndX);
        public int Top => Math.Min(BeginY, EndY);
        public int Right => Math.Max(BeginX, EndX);
        public int Bottom => Math.Max(BeginY, EndY);
        public bool Contains(int x, int y) => x >= Left && x <= Right && y >= Top && y <= Bottom;
    }

    public class WarpEntry : Entity
    {
        private static readonly Regex MapDest = new Regex(@"^\s*map\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)\s*$");

        public int X { get; set; }
        public int Y { get; set; }
        public string Dest { get; set; } = "";
        public string Condition { get; set; } = "";

        /// <summary>
        /// map.xlsx name of DestMap; kept in step with Dest by the editor.
        /// </summary>
        public string DestName { get; set; } = "";

        /// <summary>
        /// "id name" for map destinations, the dsl text otherwise.
        /// </summary>
        [DependsOn(nameof(Dest), nameof(DestName))]
        public string DestLabel => DestMap is int id ? $"{id} {DestName}".TrimEnd() : Dest;

        /// <summary>
        /// Parts of a "map(id, x, y)" destination; null for other forms such as world(...).
        /// Setting one rewrites Dest, so only Dest goes into the undo history.
        /// </summary>
        [DependsOn(nameof(Dest))]
        public int? DestMap
        {
            get => Part(1);
            set => SetPart(value, DestX, DestY);
        }

        [DependsOn(nameof(Dest))]
        public int? DestX
        {
            get => Part(2);
            set => SetPart(DestMap, value, DestY);
        }

        [DependsOn(nameof(Dest))]
        public int? DestY
        {
            get => Part(3);
            set => SetPart(DestMap, DestX, value);
        }

        private int? Part(int group)
        {
            var match = MapDest.Match(Dest ?? "");
            return match.Success ? int.Parse(match.Groups[group].Value) : null;
        }

        private void SetPart(int? map, int? x, int? y)
        {
            Dest = $"map({map ?? 0}, {x ?? 0}, {y ?? 0})";
        }
    }

    /// <summary>
    /// npc.xlsx, mob.xlsx and map.xlsx: names (npc, mob, map.0 ~ map.25) and the spawn sheets grouped by map id
    /// (npc_spawn, mob_spawn, warp).
    /// </summary>
    public class SpawnTable
    {
        private TableBook _npcBook;
        private TableBook _mobBook;
        private TableBook _mapBook;
        private TableBook _stringBook;
        private Dictionary<string, string> _texts;
        private GroupedSheet _npcSheet;
        private GroupedSheet _mobSheet;
        private GroupedSheet _warpSheet;

        public NameTable NpcNames { get; private set; }
        public NameTable MobNames { get; private set; }
        public NameTable MapNames { get; private set; }
        public int Revision { get; private set; }

        public const string NpcFile = "npc.xlsx";
        public const string MobFile = "mob.xlsx";
        public const string MapFile = "map.xlsx";
        public const string StringFile = "string.xlsx";
        private const string MapNameSheet = "string.model.map";
        private const string MapSheetPrefix = "map.";

        /// <summary>
        /// Takes the opened npc/mob/map workbooks; opening them is the slow part, so the caller can do it in parallel.
        /// </summary>
        public SpawnTable(TableBook npcBook, TableBook mobBook, TableBook mapBook, TableBook stringBook)
        {
            _npcBook = npcBook;
            _mobBook = mobBook;
            _mapBook = mapBook;
            _stringBook = stringBook;
            _texts = ReadTexts(stringBook.Workbook);
            IndexNpc();
            IndexMob();
            IndexMap();
        }

        private void IndexNpc()
        {
            _npcSheet = new GroupedSheet(_npcBook.Workbook, "npc_spawn", 4);
            NpcNames = NameTable.Read(_npcBook.Workbook, new[] { "npc" }, _texts, appearance: true);
            Revision++;
        }

        private void IndexMob()
        {
            _mobSheet = new GroupedSheet(_mobBook.Workbook, "mob_spawn", 7);
            MobNames = NameTable.Read(_mobBook.Workbook, new[] { "mob" }, _texts, appearance: true);
            Revision++;
        }

        private void IndexMap()
        {
            _warpSheet = new GroupedSheet(_mapBook.Workbook, "warp", 4);
            MapNames = NameTable.Read(_mapBook.Workbook, MapSheets, _texts);
            Revision++;
        }

        public List<string> ChangedPaths()
        {
            return new[] { _npcBook, _mobBook, _mapBook, _stringBook }.Where(book => book.Changed).Select(book => book.Path).ToList();
        }

        public SpawnTable With(IReadOnlyCollection<TableBook> books)
        {
            TableBook Newest(TableBook book) => books.FirstOrDefault(b => b.Path == book.Path) ?? book;

            var table = (SpawnTable)MemberwiseClone();
            table._npcBook = Newest(_npcBook);
            table._mobBook = Newest(_mobBook);
            table._mapBook = Newest(_mapBook);
            table._stringBook = Newest(_stringBook);
            var texts = table._stringBook != _stringBook;
            if (texts)
            {
                table._texts = ReadTexts(table._stringBook.Workbook);
            }

            if (texts || table._npcBook != _npcBook)
            {
                table.IndexNpc();
            }

            if (texts || table._mobBook != _mobBook)
            {
                table.IndexMob();
            }

            if (texts || table._mapBook != _mapBook)
            {
                table.IndexMap();
            }

            return table;
        }

        private static Dictionary<string, string> ReadTexts(XSSFWorkbook book)
        {
            var texts = new Dictionary<string, string>();
            for (int s = 0; s < book.NumberOfSheets; s++)
            {
                var sheet = book.GetSheetAt(s);
                for (int r = XlsxFile.FirstDataRow; r <= sheet.LastRowNum; r++)
                {
                    var row = sheet.GetRow(r);
                    var key = XlsxFile.Text(row, 0);
                    if (key != "")
                    {
                        texts[key] = XlsxFile.Text(row, 1);
                    }
                }
            }
            return texts;
        }

        /// <summary>
        /// Saves write the whole workbook, so one changed on disk since this table read or saved it is opened again
        /// first; otherwise the save would put back old copies of the sheets the editor does not touch.
        /// </summary>
        public void ReopenNpc()
        {
            if (_npcBook.Changed)
            {
                _npcBook = TableBook.Open(_npcBook.Path);
                IndexNpc();
            }
        }

        public void ReopenMob()
        {
            if (_mobBook.Changed)
            {
                _mobBook = TableBook.Open(_mobBook.Path);
                IndexMob();
            }
        }

        public void ReopenMap()
        {
            if (_mapBook.Changed)
            {
                _mapBook = TableBook.Open(_mapBook.Path);
                IndexMap();
            }
        }

        private static string Rows(GroupedSheet sheet, int mapId)
        {
            return string.Join("\n", sheet.Read(mapId).Select(row => string.Join("\t", row)));
        }

        public string NpcRows(int mapId) => Rows(_npcSheet, mapId);
        public string MobRows(int mapId) => Rows(_mobSheet, mapId);
        public string WarpRows(int mapId) => Rows(_warpSheet, mapId);

        public static (int X, int Y) ParsePoint(string text)
        {
            var parts = text.Split(',');
            if (parts.Length != 2 || int.TryParse(parts[0].Trim(), out var x) == false || int.TryParse(parts[1].Trim(), out var y) == false)
            {
                return (0, 0);
            }

            return (x, y);
        }

        private static int ParseInt(string text)
        {
            return int.TryParse(text, out var value) ? value : 0;
        }

        public List<NpcSpawn> ReadNpc(int mapId)
        {
            var result = new List<NpcSpawn>();
            foreach (var row in _npcSheet.Read(mapId))
            {
                var position = ParsePoint(row[2]);
                var npc = ParseInt(row[1]);
                result.Add(new NpcSpawn { Npc = npc, Info = NpcNames.Entry(npc), X = position.X, Y = position.Y, Direction = row[3] });
            }
            return result;
        }

        public List<MobSpawn> ReadMob(int mapId)
        {
            var result = new List<MobSpawn>();
            foreach (var row in _mobSheet.Read(mapId))
            {
                var begin = ParsePoint(row[1]);
                var end = ParsePoint(row[2]);
                var mob = ParseInt(row[4]);
                result.Add(new MobSpawn
                {
                    BeginX = begin.X,
                    BeginY = begin.Y,
                    EndX = end.X,
                    EndY = end.Y,
                    Count = ParseInt(row[3]),
                    Mob = mob,
                    Info = MobNames.Entry(mob),
                    Rezen = row[5],
                    Condition = row[6],
                });
            }
            return result;
        }

        public List<WarpEntry> ReadWarp(int mapId)
        {
            var result = new List<WarpEntry>();
            foreach (var row in _warpSheet.Read(mapId))
            {
                var before = ParsePoint(row[1]);
                var warp = new WarpEntry { X = before.X, Y = before.Y, Dest = row[2], Condition = row[3] };
                warp.DestName = warp.DestMap is int id ? MapNames.Find(id) : "";
                result.Add(warp);
            }
            return result;
        }

        /// <summary>
        /// Warp rows of every map in the sheet, keyed by map id.
        /// </summary>
        public Dictionary<int, List<WarpEntry>> ReadAllWarps()
        {
            return _warpSheet.MapIds.ToDictionary(id => id, ReadWarp);
        }

        /// <summary>
        /// NPC spawn rows of every map in the sheet, keyed by map id.
        /// </summary>
        public Dictionary<int, List<NpcSpawn>> ReadAllNpcs()
        {
            return _npcSheet.MapIds.ToDictionary(id => id, ReadNpc);
        }

        public void SaveNpc(int mapId, IEnumerable<NpcSpawn> spawns)
        {
            var rows = spawns.Select(s => new[] { "", s.Npc.ToString(), $"{s.X}, {s.Y}", s.Direction }).ToList();
            ReopenNpc();
            _npcSheet.Write(mapId, rows);
            _npcBook.Save();
        }

        public void SaveMob(int mapId, IEnumerable<MobSpawn> spawns)
        {
            var rows = spawns.Select(s => new[] { "", $"{s.BeginX}, {s.BeginY}", $"{s.EndX}, {s.EndY}", s.Count.ToString(), s.Mob.ToString(), s.Rezen, s.Condition }).ToList();
            ReopenMob();
            _mobSheet.Write(mapId, rows);
            _mobBook.Save();
        }

        /// <summary>
        /// Appends a map row to the map.{region} sheet and saves map.xlsx. Server settings (bgm, effect, option, ...)
        /// are copied from the template map's row; root is the new map itself.
        /// </summary>
        public void AddMap(int id, string name, string sheetName, int template)
        {
            if (MapNames.Entry(id) != null)
            {
                throw new InvalidOperationException($"map {id} is already in map.xlsx");
            }

            XlsxFile.EnsureWritable(_mapBook.Path);
            XlsxFile.EnsureWritable(_stringBook.Path);
            ReopenMap();
            var sheet = _mapBook.Workbook.GetSheet(sheetName) ?? throw new ArgumentException($"sheet {sheetName} not found in map.xlsx");
            IRow source = null;
            foreach (var candidate in MapSheets.Select(_mapBook.Workbook.GetSheet))
            {
                for (int r = XlsxFile.FirstDataRow; source == null && r <= candidate.LastRowNum; r++)
                {
                    var row = candidate.GetRow(r);
                    if (XlsxFile.Text(row, 0) == template.ToString())
                    {
                        source = row;
                        break;
                    }
                }
            }
            if (source == null)
            {
                throw new ArgumentException($"template map {template} not found in map.xlsx");
            }

            var key = $"MAP_NAME_{id}";
            if (_stringBook.Changed)
            {
                _stringBook = TableBook.Open(_stringBook.Path);
                _texts = ReadTexts(_stringBook.Workbook);
                IndexNpc();
                IndexMob();
                IndexMap();
            }

            var strings = _stringBook.Workbook.GetSheet(MapNameSheet) ?? throw new ArgumentException($"sheet {MapNameSheet} not found in {StringFile}");
            IRow text = null;
            for (int r = XlsxFile.FirstDataRow; r <= strings.LastRowNum && text == null; r++)
            {
                if (XlsxFile.Text(strings.GetRow(r), 0) == key)
                {
                    text = strings.GetRow(r);
                }
            }

            text ??= strings.CreateRow(strings.LastRowNum + 1);
            XlsxFile.SetText(text, 0, key);
            XlsxFile.SetText(text, 1, name);
            _stringBook.Save();
            _texts[key] = name;

            var nameColumn = XlsxFile.Column(sheet, "name");
            var rootColumn = XlsxFile.Column(sheet, "root");
            var regionColumn = XlsxFile.Column(sheet, "region");
            var target = sheet.CreateRow(sheet.LastRowNum + 1);
            for (int c = 0; c < source.LastCellNum; c++)
            {
                var value = c switch
                {
                    _ when c == 0 => id.ToString(),
                    _ when c == nameColumn => key,
                    _ when c == nameColumn + 1 => name,
                    _ when c == rootColumn => id.ToString(),
                    _ when c == regionColumn => sheetName[MapSheetPrefix.Length..],
                    _ => XlsxFile.Text(source, c),
                };
                XlsxFile.SetText(target, c, value, source.GetCell(c)?.CellType == CellType.Numeric);
            }
            _mapBook.Save();
            MapNames.Add(new NameEntry { Id = id, Name = name });
        }

        /// <summary>
        /// map.{region} sheets present in map.xlsx.
        /// </summary>
        public List<string> MapSheets => Enumerable.Range(0, _mapBook.Workbook.NumberOfSheets).Select(_mapBook.Workbook.GetSheetName).Where(name => name.StartsWith(MapSheetPrefix)).ToList();

        /// <summary>
        /// The map.{region} sheet holding the map's row; null when the id is not in map.xlsx.
        /// </summary>
        public string MapSheet(int id)
        {
            foreach (var name in MapSheets)
            {
                var sheet = _mapBook.Workbook.GetSheet(name);
                for (int r = XlsxFile.FirstDataRow; r <= sheet.LastRowNum; r++)
                {
                    if (XlsxFile.Text(sheet.GetRow(r), 0) == id.ToString())
                    {
                        return name;
                    }
                }
            }
            return null;
        }

        /// <summary>
        /// Removes the maps' rows from map.{region} and their npc_spawn, mob_spawn and warp groups, then saves the three
        /// workbooks. Warps of other maps that lead to them are left alone. Nothing changes when a workbook is open
        /// in another program.
        /// </summary>
        public void RemoveMaps(IReadOnlyCollection<int> ids)
        {
            XlsxFile.EnsureWritable(_mapBook.Path);
            XlsxFile.EnsureWritable(_npcBook.Path);
            XlsxFile.EnsureWritable(_mobBook.Path);
            ReopenMap();
            ReopenNpc();
            ReopenMob();
            var keys = ids.Select(id => id.ToString()).ToHashSet();
            foreach (var name in MapSheets)
            {
                var sheet = _mapBook.Workbook.GetSheet(name);
                for (int r = sheet.LastRowNum; r >= XlsxFile.FirstDataRow; r--)
                {
                    var row = sheet.GetRow(r);
                    if (row == null || keys.Contains(XlsxFile.Text(row, 0)) == false)
                    {
                        continue;
                    }

                    sheet.RemoveRow(row);
                    if (r < sheet.LastRowNum)
                    {
                        sheet.ShiftRows(r + 1, sheet.LastRowNum, -1);
                    }
                }
            }
            foreach (var id in ids)
            {
                _npcSheet.Remove(id);
                _mobSheet.Remove(id);
                _warpSheet.Remove(id);
            }
            _mapBook.Save();
            _npcBook.Save();
            _mobBook.Save();
            foreach (var id in ids)
            {
                MapNames.Remove(id);
            }
        }

        public void SaveWarp(int mapId, IEnumerable<WarpEntry> warps)
        {
            SaveWarps(new Dictionary<int, IEnumerable<WarpEntry>> { [mapId] = warps });
        }

        public void SaveWarps(IReadOnlyDictionary<int, IEnumerable<WarpEntry>> warps)
        {
            if (warps.Count == 0)
            {
                return;
            }

            ReopenMap();
            foreach (var (mapId, list) in warps)
            {
                var rows = list.Select(w => new[] { "", $"{w.X}, {w.Y}", w.Dest, w.Condition }).ToList();
                _warpSheet.Write(mapId, rows);
            }
            _mapBook.Save();
        }
    }
}
