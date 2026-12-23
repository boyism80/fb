using MapEditor.Format;

namespace ClientArt
{
    public class ClientFolder
    {
        private readonly Dictionary<string, string> _paths = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        private readonly Dictionary<string, DatArchive> _archives = new Dictionary<string, DatArchive>(StringComparer.OrdinalIgnoreCase);

        public ClientFolder(string path)
        {
            foreach (var file in Directory.EnumerateFiles(path, "*.dat", SearchOption.AllDirectories))
            {
                _paths.TryAdd(Path.GetFileName(file), file);
            }
        }

        public bool Contains(string archive) => _paths.ContainsKey(archive);

        public DatArchive this[string archive]
        {
            get
            {
                if (_archives.TryGetValue(archive, out var found) == false)
                {
                    if (_paths.TryGetValue(archive, out var path) == false)
                    {
                        throw new FileNotFoundException($"{archive} is not in the client folder");
                    }

                    found = DatArchive.Read(path);
                    _archives.Add(archive, found);
                }

                return found;
            }
        }

        public Epf ReadChunks(string shared, string name)
        {
            var epf = new Epf();
            var archive = this[shared];
            for (int i = 0; ; i++)
            {
                var chunk = $"{name}{i}";
                if (archive.Contains($"{chunk}.epf"))
                {
                    epf.Append(archive.Get($"{chunk}.epf"));
                }
                else if (this.Contains($"{chunk}.dat"))
                {
                    epf.Append(DatArchive.Read(_paths[$"{chunk}.dat"]).Get($"{chunk}.epf"));
                }
                else
                {
                    break;
                }
            }

            if (epf.Count == 0 && archive.Contains($"{name}.epf"))
            {
                epf.Append(archive.Get($"{name}.epf"));
            }

            if (epf.Count == 0)
            {
                throw new FileNotFoundException($"{name}.epf is not in the client folder");
            }

            return epf;
        }
    }
}
