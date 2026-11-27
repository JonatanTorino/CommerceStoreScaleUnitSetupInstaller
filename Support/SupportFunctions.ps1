# SupportFunctions.ps1
# Descripción: Módulo con funciones de soporte reutilizables

# Definir información del módulo
# $ModuleVersion = "1.0.1"
# $Author = "Jonatan Torino"

function Get-OSInfo {
    # Determinar si es un sistema operativo de servidor o cliente
    $osInfo = Get-CimInstance Win32_OperatingSystem
    $isServerOS = $osInfo.ProductType -ne 1 # 1 = Workstation, 2 = Domain Controller, 3 = Member Server
    return $isServerOS
}

# Assign the result of Get-OSInfo to $isServerOS (consolidated)
$isServerOS = Get-OSInfo

if ($isServerOS) {
    # En Windows Server, usar el módulo WebAdministration
    $hasWebAdmin = $null
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $hasWebAdmin = Get-Module -ListAvailable -Name WebAdministration -SkipEditionCheck
    } else {
        $hasWebAdmin = Get-Module -ListAvailable -Name WebAdministration
    }

    if ($hasWebAdmin) {
        Import-Module WebAdministration -WarningAction SilentlyContinue
    } else {
        Write-Host -ForegroundColor Yellow "El módulo WebAdministration no está disponible. Algunas funciones pueden no estar operativas."
    }
} else {
    # En Windows Cliente, usar el módulo IISAdministration si está disponible
    $hasIISAdmin = $null
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $hasIISAdmin = Get-Module -ListAvailable -Name IISAdministration -SkipEditionCheck
    } else {
        $hasIISAdmin = Get-Module -ListAvailable -Name IISAdministration
    }

    if ($hasIISAdmin) {
        Import-Module IISAdministration -WarningAction SilentlyContinue
    } else {
        Write-Host -ForegroundColor Yellow "El módulo IISAdministration no está disponible. Algunas funciones pueden no estar operativas."
    }
}

function GetEnvironmentId {
    param (
        [string]$webSite
    )
    # Obtener la ruta del archivo web.config
    $webConfigPath = GetWebConfigPath($webSite)

    # Cargar el archivo XML
    [xml]$xmlConfig = Get-Content $webConfigPath

    # Definir el XPath para buscar el nodo con el atributo key="LCS.EnvironmentId"
    $xPath = "/configuration/appSettings/add[@key='LCS.EnvironmentId']/@value"

    # Seleccionar el nodo
    $environmentIdNode = Select-Xml -Xml $xmlConfig -XPath $xPath

    # Obtener el valor del nodo
    $environmentIdValue = $environmentIdNode.Node.Value

    return $environmentIdValue
}

function GetWebConfigPath {
    param (
        [string]$webSite
    )
    # Obtiene la información del sitio web
    $sitio = Get-WebSite -Name $webSite

    # Obtiene el directorio físico del sitio web
    $physicalPath = $sitio.physicalPath

    # Construye la ruta completa del archivo web.config
    $webConfigPath = Join-Path -Path $physicalPath -ChildPath "web.config"

    return $webConfigPath
}

function GetWebSiteUrl {
    param (
        [string]$webSite
    )
    # Obtiene la información del sitio web
    $sitio = Get-WebSite -Name $webSite

    # Obtiene el binding principal
    $bindings = $sitio.bindings
    $binding = $bindings.Collection[0]
    
    # Usar una expresión regular para extraer el host
    $hostSegment = [regex]::Match($binding.bindingInformation, ':\d+:(.+)$').Groups[1].Value
    $protocol = $binding.protocol
    $url =  $protocol + "://" + $hostSegment
    return $url
}

function GetAosServiceUrl {
    [string]$webSite = "AOSService"
    
    # Obtiene la información del sitio web
    $sitio = Get-WebSite -Name $webSite

    # Obtiene el binding principal
    $bindings = $sitio.bindings
    $binding = $bindings.Collection | Where-Object { $_.bindingInformation -match "aos\." } | Select-Object -First 1
    
    # Usar una expresión regular para extraer el host y el puerto
    $hostSegment = [regex]::Match($binding.bindingInformation, ':\d+:(.+)$').Groups[1].Value
    $protocol = $binding.protocol
    $url =  $protocol + "://" + $hostSegment
    return $url
}

function GetWebSiteCertThumbprint {
    param (
        [string]$webSite = "AOSService"
    )
    # Obtiene la información del sitio web
    $sitio = Get-WebSite -Name $webSite

    # Obtiene el binding principal
    $bindings = $sitio.bindings
    $binding = $bindings.Collection[0]
    
    # Obtiene el certificado asociado al binding
    $certificado = $binding.certificateHash
    
    return $certificado
}

function PrintFileName {
    param (
        $currentFileName
    )
    # $currentFileName = $MyInvocation.MyCommand.Name
    Write-Host 
    Write-Host "========================================"
    Write-Host "    $currentFileName"
    Write-Host "========================================"
    Write-Host
}

function GetLocalHostNameCertificateThumbprint {
    # Obtener el nombre del host local
    $localHostName = $env:COMPUTERNAME  # o [System.Net.Dns]::GetHostName()
    Write-Host -ForegroundColor Green "Nombre del host local: $localHostName"
    
    # Obtener el certificado utilizando el nombre amigable
    $localhostCertThumbprint = GetCertificateThumbprint -friendlyName $localHostName
    
    if ($null -ne $localhostCertThumbprint) {
        Write-Host -ForegroundColor Green "Certificado '$localHostName' encontrado o creado: $localhostCertThumbprint"
        return $localhostCertThumbprint
    } else {
        Write-Host -ForegroundColor Red "No se pudo obtener o crear un certificado para '$localHostName'."
        return $null
    }
}

function GetCertificateThumbprint {
    param (
        [string]$friendlyName
    )

    $cert = GetCertificate -friendlyName $friendlyName

    # Buscar un certificado con el Friendly Name especificado
    $cert = $cert | Where-Object { $_.FriendlyName -eq $friendlyName } | Select-Object -First 1
    return $cert.Thumbprint
}

function GetCertificate {
    param (
        [string]$friendlyName
    )
    
    # Buscar un certificado con el Friendly Name especificado
    $cert = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object { $_.FriendlyName -eq $friendlyName }
        
    if ($null -ne $cert) {
        Write-Host -ForegroundColor Green "Certificado '$friendlyName' encontrado: $($cert.Thumbprint)"
    } else {
        Write-Host -ForegroundColor Red "Certificado con el Friendly Name '$friendlyName' no encontrado."
        CreateNewCertificate -friendlyName $friendlyName

        $cert = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object { $_.FriendlyName -eq $friendlyName } 
                
        if ($null -ne $cert) {
            Write-Host -ForegroundColor Green "Certificado '$friendlyName' creado: $($cert.Thumbprint)"
        } else {
            Write-Host -ForegroundColor Red "Error al crear el certificado '$friendlyName'."
        }
    }

    return $cert
}

function CreateNewCertificate {
    param (
        [string]$friendlyName
    )
    
    Write-Host -ForegroundColor Yellow "Creando un nuevo certificado autofirmado para '$friendlyName'."
        
    # Crear un nuevo certificado autofirmado con Key Usage y Extended Key Usage
    $certNew = New-SelfSignedCertificate -DnsName $friendlyName `
        -CertStoreLocation Cert:\LocalMachine\My `
        -KeyLength 2048 `
        -NotAfter (Get-Date).AddYears(5) `
        -FriendlyName $friendlyName `
        -KeyUsage DigitalSignature, KeyEncipherment, DataEncipherment `
        -KeyExportPolicy Exportable `
        -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.1") # Extended Key Usage: Server Authentication

    # Importar el certificado al almacén de Trusted Root Certification Authorities
    $rootStore = "Cert:\LocalMachine\Root"
    Write-Host -ForegroundColor Yellow "Importando el certificado al almacén de Trusted Root Certification Authorities."
    $certNew | Export-Certificate -FilePath "$env:TEMP\$friendlyName.cer" -Force
    Import-Certificate -FilePath "$env:TEMP\$friendlyName.cer" -CertStoreLocation $rootStore
    Remove-Item -Path "$env:TEMP\$friendlyName.cer" -Force
}

function GetJsonConfig {
    param (
        [string]$JsonFile,

        [Parameter(Mandatory = $true)]
        [string]$Suffix
    )

    $repositoryRoot = Split-Path -Parent $PSScriptRoot
    $configPath = Join-Path -Path $repositoryRoot -ChildPath 'ConfigFiles'

    if ([string]::IsNullOrEmpty($JsonFile)) {
        $environmentName = [System.Environment]::MachineName
        $defaultConfigPath = Join-Path -Path $configPath -ChildPath "$environmentName.$Suffix.json"

        Write-Host "No explicit JSON file provided. Looking for default configuration at: $defaultConfigPath"

        try {
            if (-not (Test-Path -Path $defaultConfigPath -PathType Leaf)) {
                throw [System.IO.FileNotFoundException] "Default configuration file not found: $defaultConfigPath"
            }

            Write-Host "Found default configuration file: $defaultConfigPath"
            $JsonFile = $defaultConfigPath
        }
        catch {
            Write-Error "Failed to locate configuration file: $_"
            throw
        }
    }
    else {
        if (-not (Test-Path -LiteralPath $JsonFile -PathType Leaf)) {
            $repositoryConfigPath = Join-Path -Path $repositoryRoot -ChildPath $JsonFile
            if (Test-Path -LiteralPath $repositoryConfigPath -PathType Leaf) {
                $JsonFile = $repositoryConfigPath
            }
        }
    }

    if (-not (Test-Path -LiteralPath $JsonFile -PathType Leaf)) {
        throw [System.IO.FileNotFoundException] "Configuration file not found: $JsonFile"
    }

    return (Resolve-Path -LiteralPath $JsonFile).Path
}

function Assert-NotNullOrWhiteSpace {
    param (
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [AllowNull()]
        [string]$Value
    )

    if ([string]::IsNullOrWhiteSpace($Value)) {
        throw "El parámetro de configuración '$Name' es obligatorio y no puede estar vacío."
    }

    return $Value.Trim()
}

function Test-HttpUrl {
    param (
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    [Uri]$uri = $null
    $isValid = [Uri]::TryCreate($Value, [UriKind]::Absolute, [ref]$uri) `
        -and ($uri.Scheme -eq [Uri]::UriSchemeHttp -or $uri.Scheme -eq [Uri]::UriSchemeHttps) `
        -and -not $Value.EndsWith('/', [System.StringComparison]::Ordinal)

    return $isValid
}

function Get-XmlAppSettingValue {
    param (
        [Parameter(Mandatory = $true)]
        [xml]$ConfigXml,

        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    $result = Select-Xml -Xml $ConfigXml -XPath "/configuration/appSettings/add[@key='$Key']/@value"
    if ($null -eq $result -or $null -eq $result.Node) {
        return $null
    }

    return $result.Node.Value
}

function ExistsAosServiceFolder {
    $exists = $false
    $folderName = "AosService"

    if (Test-Path Env:SERVICEDRIVE) {
        $serviceDrivePath = $env:SERVICEDRIVE
        $targetFolderPath = Join-Path -Path $serviceDrivePath -ChildPath $folderName
        if (Test-Path -Path $targetFolderPath -PathType Container) {
            $exists = $true
        } 
    }
    return $exists
}

function HasInstalledIIS {
    $isServerOS = Get-OSInfo

    $iisInstalled = $false

    if ($isServerOS) {
        # En Windows Server, usar Get-WindowsFeature
        try {
            # El módulo ServerManager puede no estar cargado por defecto en algunas sesiones
            Import-Module ServerManager -ErrorAction SilentlyContinue
            $iisFeature = Get-WindowsFeature -Name Web-Server -ErrorAction SilentlyContinue
            if ($null -ne $iisFeature -and $iisFeature.Installed) {
                $iisInstalled = $true
            }
        } catch {
            Write-Warning "No se pudo usar Get-WindowsFeature. Error: $($_.Exception.Message)"
            # Intenta un método alternativo si Get-WindowsFeature falla (menos común)
            # Podrías intentar Get-WindowsOptionalFeature aquí también como fallback,
            # aunque es menos probable que funcione si Get-WindowsFeature falló.
        }
    } else {
        # En Windows Cliente (10/11), usar Get-WindowsOptionalFeature
        try {
            $iisFeature = Get-WindowsOptionalFeature -Online -FeatureName IIS-WebServerRole -ErrorAction SilentlyContinue
            if ($null -ne $iisFeature -and $iisFeature.State -eq [Microsoft.Dism.Commands.FeatureState]::Enabled) {
                $iisInstalled = $true
            }
        } catch {
            Write-Warning "No se pudo usar Get-WindowsOptionalFeature. Error: $($_.Exception.Message)"
        }
    }

    return $iisInstalled
}

function New-LocalConfigFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [string]$ComponentSuffix
    )

    $sampleFileNameBase = "SAMPLE_Config_By_Env_(DuplicateAndRename)"

    $hostname = $env:COMPUTERNAME
    $configFolder = ".\ConfigFiles"
    $configFile = "$hostname.$ComponentSuffix"
    $jsonFile = "$configFolder\$configFile.json"
    $jsonBackupFile = $null
    
    # Creo una copia de backup de existir una versión actual
    if (Test-Path -Path $jsonFile -PathType Leaf) {
        $fileCount = (Get-ChildItem -Path $configFolder -Filter "$configFile*" -File | Measure-Object).Count
        if ($fileCount -gt 0) {
            $jsonBackupFile = "$configFile.BK$fileCount.json"
            Rename-Item $jsonFile -NewName $jsonBackupFile
            $jsonBackupFile = "$configFolder\$jsonBackupFile"
        }
    }

    # Copy the sample file to the target file path
    Copy-Item -LiteralPath "$configFolder\$sampleFileNameBase.$ComponentSuffix.json" -Destination $jsonFile -Force

    # Return both the new config file and backup file paths (if any)
    return [PSCustomObject]@{
        ConfigFile = $jsonFile
        BackupFile = $jsonBackupFile
    }
}

function Get-CSUParameters{
    param (
        [ValidateNotNullOrEmpty()]
        [string]$jsonFile
    )

    if (-not (Test-Path -LiteralPath $jsonFile -PathType Leaf)) {
        throw [System.IO.FileNotFoundException] "Configuration file not found: $jsonFile"
    }

    try {
        $json = Get-Content -LiteralPath $jsonFile -Raw -Encoding utf8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "No se pudo cargar el archivo JSON '$jsonFile': $($_.Exception.Message)"
    }

    if ($null -eq $json) {
        throw "El archivo JSON '$jsonFile' no contiene configuración."
    }

    return [PSCustomObject]@{
        SetupPath = $json.CSUSetupPath
        ChannelConfig = $json.CSUChannelConfig
        HttpPort = $json.CSUHttpPort
        RetailServerURL = $json.RetailServerURL
        CPOSUrl = $json.CPOSUrl
        Thumbprint = $json.Thumbprint
        RetailServerAadClientId = $json.RetailServerAadClientId
        CposAadClientId = $json.CposAadClientId
        AsyncClientAadClientId = $json.AsyncClientAadClientId
        IntervalAsyncClient = $json.IntervalAsyncClient
        EnvironmentId = $json.EnvironmentId
        AppInsightsInstrumentationKey = $json.AppInsightsInstrumentationKey
    }
}

function Get-HWSParameters{
    param (
        [ValidateNotNullOrEmpty()]
        [string]$jsonFile
    )

    # Cargar el archivo JSON
    $json = Get-Content $jsonFile -Raw -Encoding utf8 | ConvertFrom-Json

    # Obtener los parámetros de configuración
    $setupPath = $json.HWSSetupPath
    $configXml = $json.HWSChannelConfig

    [xml]$HwsConfigXml = Get-Content $configXml
    $xPathHardwareStationHttpsPort = "/configuration/appSettings/add[@key='HardwareStationHttpsPort']/@value"
    $httpPort = (Select-Xml -Xml $HwsConfigXml -XPath $xPathHardwareStationHttpsPort).Node.Value

    $xPathHardwareStationRefRetailServerUrl = "/configuration/appSettings/add[@key='HardwareStationRefRetailServerUrl']/@value"
    $RetailServerURL = (Select-Xml -Xml $HwsConfigXml -XPath $xPathHardwareStationRefRetailServerUrl).Node.Value

    return [PSCustomObject]@{
        SetupPath = $setupPath
        Config = $configXml
        HttpPort = $httpPort
        RetailServerURL = $RetailServerURL
    }
}

function Invoke-CSUInstaller {
    # Corre el instalador sealed del CSU con los parámetros del JSON y devuelve su código de salida.
    # Usa rutas relativas: se llama desde la raíz del repositorio.
    param (
        [Parameter(Mandatory = $true)]
        $Csu
    )

    # Quitar la marca "unblock" del archivo descargado
    Unblock-File -Path $Csu.SetupPath

    $RetailServerAadResourceId = "api://" + $Csu.RetailServerAadClientId

    # Construye el comando usando las variables
    $command = "$($Csu.SetupPath) install"`
        + " --Config `"$($Csu.ChannelConfig)`""`
        + " --port " + $Csu.HttpPort`
        + " --SslCertThumbprint " + $Csu.Thumbprint`
        + " --AsyncClientCertThumbprint " + $Csu.Thumbprint`
        + " --RetailServerCertThumbprint " + $Csu.Thumbprint`
        + " --RetailServerAadResourceId $RetailServerAadResourceId"`
        + " --RetailServerAadClientId " + $Csu.RetailServerAadClientId`
        + " --CposAadClientId " + $Csu.CposAadClientId`
        + " --AsyncClientAadClientId " + $Csu.AsyncClientAadClientId`
        + " --TrustSqlServerCertificate" `
        + " --SkipScaleUnitHealthCheck"
    # Ej de como usar condicionales para concatenar parámetros
    # + $(if ($skipOPOSCheck) { " --skipOPOSCheck"} )

    Write-Host $command
    # Out-Host: la salida del instalador se muestra y no se mezcla con el código de salida que devuelve la función
    Invoke-Expression $command | Out-Host
    return $LASTEXITCODE
}

function Invoke-CSUPostInstall {
    # Corre los scripts de PostInstall en orden. Usa rutas relativas: se llama desde la raíz del repositorio.
    param (
        [Parameter(Mandatory = $true)]
        $Csu
    )

    .\PostInstall\AddHealthCheckAndEnableSwaggerSetting.ps1
    .\PostInstall\ChangeAsyncInterval.ps1 $Csu.IntervalAsyncClient
    .\PostInstall\ChangeDefaultTimeout.Pos.Framework.js.ps1
    .\PostInstall\ChangePosConfig.ps1 $Csu.RetailServerURL #La instalacion del RSSU posee una URL local, con este ps1 se cambia por la URL pública
    .\PostInstall\SetupIISWebSiteCSU.ps1 $Csu.RetailServerURL
}

function Get-ChannelConfigPath {
    # Resuelve CSUChannelConfig del JSON: tal cual, relativo al JSON o relativo a la raíz del repositorio.
    param (
        [Parameter(Mandatory = $true)]
        $Csu,

        [Parameter(Mandatory = $true)]
        [string]$JsonFile
    )

    $candidatePaths = @(
        $Csu.ChannelConfig,
        (Join-Path -Path (Split-Path -Parent $JsonFile) -ChildPath $Csu.ChannelConfig),
        (Join-Path -Path (Split-Path -Parent $PSScriptRoot) -ChildPath $Csu.ChannelConfig)
    )
    foreach ($candidatePath in $candidatePaths) {
        if (Test-Path -LiteralPath $candidatePath -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidatePath).Path
        }
    }

    throw "El archivo ChannelConfig '$($Csu.ChannelConfig)' no existe."
}

function Assert-ChannelConfigHQ {
    # Controla a qué HQ apunta StoreSystemAosUrl del configuration file:
    # Local para un OneBox (el AOS de esta máquina), Remote para un UDE (cualquier otro).
    param (
        [Parameter(Mandatory = $true)]
        [string]$ChannelConfigPath,

        [Parameter(Mandatory = $true)]
        [ValidateSet('Local', 'Remote')]
        [string]$Expected
    )

    [xml]$channelConfigXml = Get-Content -LiteralPath $ChannelConfigPath -Raw -ErrorAction Stop
    $aosUrl = Assert-NotNullOrWhiteSpace -Name 'StoreSystemAosUrl' -Value (Get-XmlAppSettingValue -ConfigXml $channelConfigXml -Key 'StoreSystemAosUrl')

    [Uri]$aosUri = $null
    if (-not [Uri]::TryCreate($aosUrl, [UriKind]::Absolute, [ref]$aosUri)) {
        throw "StoreSystemAosUrl no es una URL válida: $aosUrl"
    }
    Write-Host "HQ del configuration file: $aosUrl"

    $localHosts = @()
    try {
        $localHosts = @(Get-WebBinding -Name 'AOSService' -ErrorAction Stop |
            ForEach-Object { ($_.bindingInformation -split ':')[-1] } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    }
    catch {
        Write-Host -ForegroundColor Yellow "No se pudieron leer los bindings del sitio AOSService: $($_.Exception.Message)"
    }

    if ($localHosts.Count -eq 0) {
        Write-Host -ForegroundColor Yellow "No se encontró un AOS local para comparar; se sigue sin este control."
        return
    }

    $isLocal = $localHosts -contains $aosUri.Host
    if ($Expected -eq 'Remote' -and $isLocal) {
        throw "StoreSystemAosUrl ($aosUrl) es el AOS de esta máquina. Para un OneBox usar InstallCSU.ps1; para un UDE, descargar el configuration file desde el HQ del UDE."
    }
    if ($Expected -eq 'Local' -and -not $isLocal) {
        throw "StoreSystemAosUrl ($aosUrl) no es el AOS de esta máquina. Para un UDE usar InstallCSU.UDE.ps1."
    }
}

function Invoke-LocalSql {
    param (
        [Parameter(Mandatory = $true)]
        [string]$Query
    )

    $sqlcmd = Get-Command -Name sqlcmd.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1
    # Continue: en PowerShell 5.1, con Stop, una línea de stderr redirigida corta el script antes de leer el código de salida
    $ErrorActionPreference = 'Continue'
    $output = & $sqlcmd.Source -S $env:COMPUTERNAME -E -b -h -1 -W -Q "SET NOCOUNT ON; $Query" 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "sqlcmd falló con código $LASTEXITCODE`: $($output | Out-String)"
    }
    return $output
}

function Remove-ChannelDatabase {
    param (
        [string]$DatabaseName = 'RetailChannelDatabase'
    )

    PrintFileName "DROP DATABASE [$DatabaseName]"

    $databaseId = (Invoke-LocalSql -Query "SELECT DB_ID(N'$DatabaseName')" | Out-String).Trim()
    if ($databaseId -eq 'NULL' -or [string]::IsNullOrWhiteSpace($databaseId)) {
        Write-Host "La base $DatabaseName no existe; no hay nada que borrar."
        return
    }

    # SINGLE_USER con ROLLBACK IMMEDIATE corta las conexiones abiertas del CSU anterior
    Invoke-LocalSql -Query "ALTER DATABASE [$DatabaseName] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$DatabaseName];" | Out-Host
    Write-Host -ForegroundColor Green "Base $DatabaseName borrada."
}

function Test-CSUHealth {
    # Health check del CSU: https://<CSU>/healthcheck?testname=ping, con DBCheck y RealtimeServiceCheck en Succeeded
    param (
        [Parameter(Mandatory = $true)]
        [string]$RetailServerURL,

        [int]$Attempts = 5,

        [int]$WaitSeconds = 30
    )

    PrintFileName 'Health check del CSU'

    $baseUrl = $RetailServerURL -replace '/Commerce$', ''
    $healthCheckUrl = "$baseUrl/healthcheck?testname=ping"
    $requiredChecks = @('DBCheck', 'RealtimeServiceCheck')

    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        Write-Host "Intento $attempt de $Attempts`: $healthCheckUrl"
        try {
            $content = (Invoke-WebRequest -Uri $healthCheckUrl -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop).Content

            $results = @{}
            foreach ($check in $requiredChecks) {
                # Tabla HTML con columnas Test Name, Data, Result Text, Test Status y Test Severity:
                # el check está en Data y el estado en Test Status
                $match = [regex]::Match($content, "<td>\s*$check\s*</td>\s*<td>[^<]*</td>\s*<td>\s*([^<]*?)\s*</td>")
                $results[$check] = if ($match.Success) { $match.Groups[1].Value } else { 'No encontrado' }
            }

            foreach ($check in $requiredChecks) {
                $color = if ($results[$check] -eq 'Succeeded') { 'Green' } else { 'Yellow' }
                Write-Host -ForegroundColor $color "  $check`: $($results[$check])"
            }

            if (@($requiredChecks | Where-Object { $results[$_] -ne 'Succeeded' }).Count -eq 0) {
                return $true
            }
        }
        catch {
            Write-Host -ForegroundColor Yellow "  Sin respuesta: $($_.Exception.Message)"
        }

        if ($attempt -lt $Attempts) {
            Start-Sleep -Seconds $WaitSeconds
        }
    }

    return $false
}

function Invoke-CSUInstallation {
    # Tramo común de InstallCSU.ps1 e InstallCSU.UDE.ps1, después de sus pasos previos:
    # Hosting Bundle, DROP opcional de la base del CSU, instalador, PostInstall y health check.
    # Usa rutas relativas: se llama desde la raíz del repositorio.
    param (
        [Parameter(Mandatory = $true)]
        $Csu,

        [switch]$DropChannelDatabase,

        [switch]$SkipHostingBundle
    )

    if (-not $SkipHostingBundle) {
        winget install Microsoft.DotNet.HostingBundle.10
    }

    if (-not (Test-Path -Path $Csu.SetupPath -PathType Leaf)) {
        throw "Archivo instalador no encontrado: $($Csu.SetupPath). Revisar que CSUSetupPath del JSON tenga la ruta completa al instalador."
    }

    if ($DropChannelDatabase) {
        Remove-ChannelDatabase
    }
    else {
        Write-Host -ForegroundColor Yellow "Sin -DropChannelDatabase: si RetailChannelDatabase existe, el instalador la reutiliza."
    }

    $exitCode = Invoke-CSUInstaller -Csu $Csu
    if ($exitCode -ne 0) {
        throw "El instalador del CSU terminó con código $exitCode."
    }

    Invoke-CSUPostInstall -Csu $Csu

    if (-not (Test-CSUHealth -RetailServerURL $Csu.RetailServerURL)) {
        throw "El health check del CSU no dio DBCheck y RealtimeServiceCheck en Succeeded."
    }
}
