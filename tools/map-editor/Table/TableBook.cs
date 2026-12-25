using System.IO;
using NPOI.XSSF.UserModel;

namespace MapEditor.Table
{
    public class TableBook
    {
        private DateTime _written;

        public string Path { get; private init; }
        public XSSFWorkbook Workbook { get; private init; }
        public bool Changed => File.GetLastWriteTimeUtc(Path) != _written;

        public static TableBook Open(string path)
        {
            var written = File.GetLastWriteTimeUtc(path);
            return new TableBook { Path = path, Workbook = XlsxFile.Open(path), _written = written };
        }

        public void Save()
        {
            _written = default;
            _written = XlsxFile.Save(Workbook, Path);
        }
    }
}
