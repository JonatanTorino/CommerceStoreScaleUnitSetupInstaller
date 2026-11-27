#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Instala el CSU en un CHE contra el HQ de un UDE.

.DESCRIPTION
    Tiene los mismos parámetros y pasos que InstallCSU.ps1, salvo los que escriben en la AxDB local:
    en un UDE no hay acceso a esa base, así que la configuración del HQ (apps de Entra, identity
    provider, channel database, channel profile) se carga en el UDE antes de correr este script,
    y el configuration file se descarga desde ese HQ.

    Pasos: controles del JSON y del XML, claves de TLS, Hosting Bundle, DROP opcional de
    RetailChannelDatabase, instalador, PostInstall y health check del CSU.

.PARAMETER jsonFile
    JSON del CSU para el UDE. Por defecto, ConfigFiles\<hostname>.UDE.CSU.json.
    CSUChannelConfig apunta al configuration file descargado del HQ del UDE.

.PARAMETER DropChannelDatabase
    Borra RetailChannelDatabase del SQL local antes de instalar, para que el instalador la cree
    de nuevo. Sin este switch, la base existente se conserva.

.EXAMPLE
    .\InstallCSU.UDE.ps1 -jsonFile .\ConfigFiles\MiCHE.UDE.CSU.json -DropChannelDatabase
#>

[CmdletBinding()]
param (
    [string]$jsonFile
    ,
    [switch]$DropChannelDatabase = $false
    ,
    [Alias('skipHostingBudle')]
    [switch]$skipHostingBundle = $false
    ,
    [switch]$skipCheckGitRepoUpdated = $false
)

Push-Location -LiteralPath $PSScriptRoot
try {
    . .\Support\SupportFunctions.ps1

    if (!$skipCheckGitRepoUpdated) {
        .\Support\CheckGitRepoUpdated.ps1 . # el . representa el directorio actual
    }

    $jsonFile = GetJsonConfig -jsonFile $jsonFile -Suffix "UDE.CSU"
    $csu = . Get-CSUParameters $jsonFile

    # No se corren InsertApplicationInsightConfigInAxDB.ps1 ni InsertCmmSDKDataInAxDB.ps1 (escriben en la AxDB local),
    # ni ReplaceXmlAppInsightsInstrumentationKey.ps1 (pisaría las claves que trae el XML del HQ del UDE).
    .\PreInstall\CSUCheckJsonFile.ps1 $jsonFile
    Assert-ChannelConfigHQ -ChannelConfigPath (Get-ChannelConfigPath -Csu $csu -JsonFile $jsonFile) -Expected Remote
    .\PreInstall\CheckRegeditEntriesDependency.ps1

    PrintFileName $MyInvocation.MyCommand.Name

    Invoke-CSUInstallation -Csu $csu -DropChannelDatabase:$DropChannelDatabase -SkipHostingBundle:$skipHostingBundle

    Write-Host -ForegroundColor Green "CSU instalado contra el HQ del UDE. Seguir en el HQ del UDE con el full data sync 9999 del channel database."
}
finally {
    Pop-Location
}
