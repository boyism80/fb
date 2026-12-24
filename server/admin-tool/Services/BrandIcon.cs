namespace AdminTool.Services
{
    public static class BrandIcon
    {
        private static readonly string IconPath = Path.Combine(AppContext.BaseDirectory, "baram.ico");

        public static readonly string Source = File.Exists(IconPath)
            ? $"data:image/x-icon;base64,{Convert.ToBase64String(File.ReadAllBytes(IconPath))}"
            : null;
    }
}
