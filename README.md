# PowerShell Mini Projects

## Third-edition companion

[Download the third-edition ZIP](https://raw.githubusercontent.com/hooman8/powershell-lab-files/edition-3/downloads/powershell-labs-edition-3.zip)

These are the working files for Hooman Pegahmehr’s *PowerShell Mini Projects*. Unzip the download into a writable folder. Open `pwsh` in the extracted folder containing this README and run the first project.

```powershell
Set-Location ./labs/01
./Run-Lab.ps1
```

Look for four inventory results. R100 matches, R200 changed location, R300 is missing from the destination, and R400 appears only in the destination. The scripts use fictional data. Many create a temporary folder or write an output file you can inspect. To retain the variables from an exercise, dot-source its script in a fresh PowerShell session, for example `. ./Run-Lab.ps1`. The second dot begins the file path.

## Find your project

Start each row from the indicated folder. Use PowerShell 7, and use 7.4 or later for the capstone and bonus. Where supplied, `Start-Lab.ps1` creates the sample inputs for solving the chapter yourself. `Run-Lab.ps1` includes setup and the worked solution.

| Folder | Run or open | What to check |
| --- | --- | --- |
| [labs/01](labs/01) | `./Run-Lab.ps1` | The four SKUs have four different outcomes. |
| [labs/02](labs/02) | `./Run-Lab.ps1` | The supplied six-row input produces five findings across four rejected rows. The run recreates `quality-sample.csv`. |
| [labs/03](labs/03) | `./Run-Lab.ps1` | The recursive and stack walks agree on four folders. |
| [labs/04](labs/04) | `./Run-Lab.ps1` | The first scan finds one duplicate pair. The added SVG comment changes the second scan. |
| [labs/05](labs/05) | `./Run-Lab.ps1` | The watcher receives the creation of `delivery.csv`. |
| [labs/06](labs/06) | `./Run-Offline.ps1` | A simulated message produces one hash-named CSV. For the live exercise, follow the book with classic Outlook on Windows in a test inbox. |
| [labs/07](labs/07) | `./Run-Lab.ps1` | The import counter reaches two and the report counter stays at one. |
| [labs/08](labs/08) | `./Run-Offline.ps1` | Read the fictional event’s provider, event ID, and record ID. Windows users can also run `Read-WindowsEvents.ps1` or `Watch-WindowsEvents.ps1`. |
| [labs/09](labs/09) | `./Run-Lab.ps1` | The first step downloads LiteDB 5.0.21 from NuGet. The queries print two component names and a count of one. In a fresh process, run `./Run-LookupExercise.ps1` for the production and training lookups. |
| [labs/10](labs/10) | `./Run-Demo.ps1` | With `sqlite3` on PATH, a fresh `metrics.sqlite` gets two demo readings. Subsequent runs append to it. Use a fresh copy of the lab folder to repeat the original counts. |
| [labs/11](labs/11) | `./Run-Lab.ps1` | The round-trip retains `0007`, the pipe inside the dock name, and `Montréal`. Follow the optional SQL Server section before using `Export-SqlInventory.ps1` with your own approved database and read-only identity. |
| [labs/12](labs/12) | See **Windows scheduling** below | A successful task adds a new demo reading to the database. |
| [labs/13](labs/13) | In one terminal, `./Start-MetricsApi.ps1`. In another, `./Run-Client.ps1`. | A fresh local server assigns ID 1. The final collection is empty. Stop the listener with Ctrl+C. |
| [labs/14](labs/14) | `node ./run-lab-task.cjs import` | With `node` and `pwsh` on PATH, the import returns three items. Try `report` for one. |
| [labs/15](labs/15/README.md) | Open the capstone guide | Follow one delivery from the inbox into the API and archive. |
| [labs/bonus](labs/bonus) | `./Run-Lab.ps1` | The script simulates two stops. The recovered run prints `AlreadyImported`, two inventory rows, and a matching archive hash. Requires the `sqlite3` CLI with JSON support. |

## Windows scheduling

In PowerShell 7 on Windows, open `labs/12` in a terminal with the ScheduledTasks module and `sqlite3.exe` available. The chapter uses the current, signed-in account. Keep the same terminal open so the generated task name and paths remain available.

```powershell
. ./Register-LabTask.ps1
. ./Start-LabTask.ps1
```

After the task finishes, run the following commands. Check its run time and the new database row before confirming removal of the lab task.

```powershell
. ./Inspect-LabTask.ps1
. ./Remove-LabTask.ps1
```

## Check the download

The book lists additional software per lab. No project-wide environment variables are required. From the folder where you downloaded the ZIP, run `Get-FileHash -Algorithm SHA256 -LiteralPath ./powershell-labs-edition-3.zip`. Compare its digest with the [published ZIP checksum](https://raw.githubusercontent.com/hooman8/powershell-lab-files/edition-3/downloads/powershell-labs-edition-3.zip.sha256). The extracted `SHA256SUMS.txt` records the checksum of each distributed file for comparison after extraction.
