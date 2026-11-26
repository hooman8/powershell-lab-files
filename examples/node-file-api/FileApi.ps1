#Requires -Version 7.4
#Requires -Modules Microsoft.PowerShell.SecretManagement
#Requires -Modules Microsoft.PowerShell.SecretStore

function Get-FileApiToken {
    $settings = Get-SecretStoreConfiguration -ErrorAction Stop
    if ($settings.Authentication -ne 'Password') {
        throw 'Use a password-protected SecretStore for this lab.'
    }
    $vault = 'MiniProjectsFileApi'
    $token = Get-Secret -Name 'FileApiToken' -Vault $vault -ErrorAction Stop
    if ($token -isnot [securestring]) {
        throw 'Save FileApiToken as a SecureString in MiniProjectsFileApi.'
    }
    $token
}

function Invoke-FileApi {
    [CmdletBinding(DefaultParameterSetName = 'Metadata')]
    param(
        [Parameter(Mandatory)] [securestring]$Token,
        [Parameter(Mandatory)] [ValidateSet('GET', 'POST', 'PATCH', 'PUT', 'DELETE')]
        [string]$Method,
        [Parameter(Mandatory)] [ValidatePattern('^/api/(files|inbox)(?:/|$)')]
        [string]$Path,
        [Parameter(ParameterSetName = 'Metadata')]
        [System.Collections.IDictionary]$Json,
        [Parameter(Mandatory, ParameterSetName = 'Upload')] [string]$InFile,
        [Parameter(Mandatory, ParameterSetName = 'Download')] [string]$OutFile
    )

    $request = @{
        Uri                            = "http://127.0.0.1:8766$Path"
        Method                         = $Method
        Authentication                 = 'Bearer'
        Token                          = $Token
        AllowUnencryptedAuthentication = $true
        MaximumRedirection             = 0
        NoProxy                        = $true
        TimeoutSec                     = 15
        ErrorAction                    = 'Stop'
    }
    if ($PSBoundParameters.ContainsKey('Json')) {
        $request.Body = ConvertTo-Json -InputObject $Json -Compress
        $request.ContentType = 'application/json'
    }
    if ($PSCmdlet.ParameterSetName -eq 'Upload') {
        $request.InFile = $InFile
        $request.ContentType = 'application/octet-stream'
    }
    if ($PSCmdlet.ParameterSetName -eq 'Download') {
        $request.OutFile = $OutFile
    }
    Invoke-RestMethod @request
}
