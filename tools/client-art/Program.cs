using ClientArt;

if (args is ["map", var file, var folder])
{
    MapArt.Export(new ClientFolder(folder), file);
    return 0;
}

if (args.Length < 3)
{
    Console.Error.WriteLine("usage: client-art <output> <scripts> <version>=<client folder> ...");
    Console.Error.WriteLine("       client-art map <output file> <6.51 client folder>");
    return 1;
}

var output = args[0];
Directory.CreateDirectory(output);
EffectUsage.Export(args[1], output);
foreach (var argument in args.Skip(2))
{
    var split = argument.IndexOf('=');
    if (split < 1)
    {
        Console.Error.WriteLine($"{argument} is not <version>=<client folder>");
        return 1;
    }

    var version = argument[..split];
    var client = new ClientFolder(argument[(split + 1)..]);
    CharacterArt.Export(client, version, output);
    ItemArt.Export(client, version, output);
    MobArt.Export(client, version, output);
    EffectArt.Export(client, version, output);
}

return 0;
