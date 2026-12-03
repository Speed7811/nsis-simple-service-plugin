using System;
using System.IO;
using System.ServiceProcess;

public sealed class SimpleSCTestService : ServiceBase
{
    private const string NameOption = "--name";
    private const string ArgumentsFileOption = "--arguments-file";
    private const string FailOnStartOption = "--fail-on-start";
    private const string DefaultServiceName = "SimpleSCTest";
    private const string ArgumentSeparator = "|";

    private readonly string argumentsFile;
    private readonly bool failOnStart;

    private SimpleSCTestService(string serviceName, string argumentsFile, bool failOnStart)
    {
        ServiceName = serviceName;
        CanStop = true;
        CanPauseAndContinue = true;
        AutoLog = false;
        this.argumentsFile = argumentsFile;
        this.failOnStart = failOnStart;
    }

    protected override void OnStart(string[] args)
    {
        if (failOnStart)
        {
            throw new InvalidOperationException("The test service was configured to fail on start.");
        }

        if (!string.IsNullOrEmpty(argumentsFile))
        {
            File.WriteAllText(argumentsFile, string.Join(ArgumentSeparator, args));
        }
    }

    public static int Main(string[] commandLine)
    {
        string serviceName = DefaultServiceName;
        string argumentsFile = null;
        bool failOnStart = false;

        for (int index = 0; index < commandLine.Length; index++)
        {
            string option = commandLine[index];

            if (option == NameOption && index + 1 < commandLine.Length)
            {
                serviceName = commandLine[++index];
            }
            else if (option == ArgumentsFileOption && index + 1 < commandLine.Length)
            {
                argumentsFile = commandLine[++index];
            }
            else if (option == FailOnStartOption)
            {
                failOnStart = true;
            }
        }

        Run(new SimpleSCTestService(serviceName, argumentsFile, failOnStart));
        return 0;
    }
}
