#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Instala el CSU en un OneBox (o un CHE) contra el HQ de la misma máquina.

.DESCRIPTION
    Configura el HQ escribiendo en la AxDB local (Application Insights, AadClientIds y perfil de
    Commerce SDK) y después instala el CSU. Para instalarlo contra el HQ de un UDE, usar
    InstallCSU.UDE.ps1, que tiene los mismos parámetros.

    Pasos: controles del JSON y del XML, claves de TLS, escritura en la AxDB, claves de
    Application Insights en el XML, Hosting Bundle, DROP opcional de RetailChannelDatabase,
    instalador, PostInstall y health check del CSU.

.PARAMETER jsonFile
    JSON del CSU. Por defecto, ConfigFiles\<hostname>.CSU.json.

.PARAMETER DropChannelDatabase
    Borra RetailChannelDatabase del SQL local antes de instalar, para que el instalador la cree
    de nuevo. Sin este switch, la base existente se conserva.

.EXAMPLE
    .\InstallCSU.ps1 -DropChannelDatabase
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

    $jsonFile = GetJsonConfig -jsonFile $jsonFile -Suffix "CSU"
    $csu = . Get-CSUParameters $jsonFile

    .\PreInstall\CSUCheckJsonFile.ps1 $jsonFile
    Assert-ChannelConfigHQ -ChannelConfigPath (Get-ChannelConfigPath -Csu $csu -JsonFile $jsonFile) -Expected Local
    .\PreInstall\CheckRegeditEntriesDependency.ps1
    .\PreInstall\InsertApplicationInsightConfigInAxDB.ps1 $jsonFile
    .\PreInstall\InsertCmmSDKDataInAxDB.ps1 $jsonFile
    .\PreInstall\ReplaceXmlAppInsightsInstrumentationKey.ps1 $jsonFile

    PrintFileName $MyInvocation.MyCommand.Name

    Invoke-CSUInstallation -Csu $csu -DropChannelDatabase:$DropChannelDatabase -SkipHostingBundle:$skipHostingBundle

    Write-Host -ForegroundColor Green "CSU instalado contra el HQ de esta máquina."
}
finally {
    Pop-Location
}
