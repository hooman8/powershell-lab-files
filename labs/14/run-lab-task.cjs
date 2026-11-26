const { execFile } = require('node:child_process');
const { join } = require('node:path');
const { promisify } = require('node:util');

const runProcess = promisify(execFile);

async function main() {
    const task = process.argv[2] ?? 'import';
    if (!['import', 'report'].includes(task)) {
        throw new Error('Choose import or report.');
    }

    const script = join(__dirname, 'Get-LabTask.ps1');
    const args = [
        '-NoProfile', '-NonInteractive', '-File', script, '-Task', task
    ];
    if (process.argv[3] === '--simulate-failure') {
        args.push('-SimulateFailure');
    }
    const { stdout } = await runProcess('pwsh', args, {
        timeout: 10_000,
        maxBuffer: 256 * 1024
    });

    const result = JSON.parse(stdout);
    console.log(`${result.task}: ${result.items} item(s), status ${result.status}`);
}

main().catch((error) => {
    console.error(error.stderr?.trim() || error.message);
    process.exitCode = 1;
});
