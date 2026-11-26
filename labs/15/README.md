# Lab 15 · File API capstone

The complete project is in [examples/node-file-api](../../examples/node-file-api). In a PowerShell terminal starting in this `labs/15` folder, enter the project.

```powershell
Set-Location ../../examples/node-file-api
Get-ChildItem -Name
```

You should see `compose.yaml`, `Dockerfile`, `server.mjs`, `new-token.mjs`, `FileApi.ps1`, `Watch-Inbox.ps1`, `package.json`, `package-lock.json`, and `server.test.mjs`. The ZIP also includes the hidden ignore files. Keep the lockfile with the manifests when you build.

## Run the project

1. Open Lab 15 in the book and begin at **Prepare the environment**. Use PowerShell 7.4 or later, Docker with Compose, and the two PowerShell vault modules named in the chapter. Docker supplies Node.js for the server. The project binds the API to `127.0.0.1:8766`.
2. Follow the chapter to build the image, initialize the token in its volume, and save the token to your password-protected SecretStore. The first health request should show `status` equal to `ok`.
3. Use the client helper in your inspection terminal to create a record, upload bytes, download them, and compare file hashes. Look for `True`. Then follow the watcher and replay exercises. Keep the inspection prompt available for verifying which files the server accepted.

## Check the supplied server code

With Node.js 24 or later and npm on the host, run these commands in `examples/node-file-api`. They install the lockfile’s dependencies and start the integration test in its own temporary workspace.

```powershell
npm ci
npm test
```

Expect one passing test and zero failures. The test uses a temporary database and a loopback listener. It handles its own test authentication and exercises a restart. A report of zero tests means the test file was missing or the command ran from another folder. The chapter’s manual upload, download, and replay exercises are available to readers using only Docker and PowerShell.
