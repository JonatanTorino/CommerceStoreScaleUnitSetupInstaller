# Commerce Store Scale Unit Setup Installer

Este repositorio contiene varios scripts para la instalación inicial de un Commerce Scale Unit (SEALED) estándar de Microsoft. A continuación, se describe el contenido de cada directorio y los scripts que contiene.

## Directorios y Scripts

### ConfigFiles

Este directorio contiene archivos de configuración necesarios para la instalación.

- `SAMPLE_Config_By_Env_(DuplicateAndRename).CSU.json`: Archivo de configuración de muestra para el Commerce Scale Unit. Debe ser duplicado y renombrado según el entorno.
- `SAMPLE_Config_By_Env_(DuplicateAndRename).HWS.json`: Archivo de configuración de muestra para el Hardware Station. Debe ser duplicado y renombrado según el entorno.
- `CommerceChannelConfig.xml`: Archivo XML de configuración del canal de comercio.
- `HardwareStationConfig.xml`: Archivo XML de configuración del Hardware Station.

### Deprecados

Este directorio contiene scripts que han sido discontinuados.

- `ChangeIISWebSitesPath.ps1`: Cambia el PhysicalPath de los sitios web en IIS.
- `RestoreIISWebSitesPath.ps1`: Restaura el PhysicalPath original de los sitios web en IIS.

### PreInstall

Este directorio contiene scripts que se ejecutan antes de la instalación principal.

- `CSUCheckJsonFile.ps1`: Verifica que el archivo JSON de configuración tenga todos los datos necesarios.
- `CheckRegeditEntriesDependency.ps1`: Ajusta las claves del registro para el uso de TLS.
- `InsertApplicationInsightConfigInAxDB.ps1`: Configura Application Insight en AxDB para telemetría.
- `InsertApplicationInsightConfigInAxDB.sql`: Script SQL para insertar la configuración de Application Insight en AxDB.
- `InsertCmmSDKAzureActiveClientId.ps1`: Inserta los AadClientIds y el perfil de comercio en AxDB.
- `InsertCmmSDKAzureActiveClientId.sql`: Script SQL para insertar los Azure Active Directory Client IDs en AxDB.
- `InsertCmmSDKDataInAxDB.ps1`: Inserta datos de configuración en AxDB.
- `InsertCmmSDKProfileConfig.sql`: Script SQL para insertar la configuración del perfil en AxDB.
- `ReplaceXmlAppInsightsInstrumentationKey.ps1`: Reemplaza las claves de AppInsightsInstrumentation en el archivo XML de configuración.
- `HWSCheckConfigSetting.ps1`: Configura y valida las configuraciones del Hardware Station en el archivo XML al que hace referencia el JSON de entrada.

### PostInstall

Este directorio contiene scripts que se ejecutan después de la instalación principal.

- `AddHealthCheckAndEnableSwaggerSetting.ps1`: Agrega configuraciones de HealthCheck y habilita Swagger.
- `ChangeAsyncInterval.ps1`: Cambia los intervalos de sincronización del AsyncClient.
- `ChangeDefaultTimeout.Pos.Framework.js.ps1`: Cambia el tiempo de espera predeterminado en Pos.Framework.js.
- `ChangePosConfig.ps1`: Cambia la configuración del RetailServer por defecto que consulta el POS para activar dispositivos.
- `SetupIISWebSiteCSU.ps1`: Configura el nuevo sitio web de IIS para CSU, con el hostname y bindings del RetailServer para habilitar el acceso público de internet.

### Support

Este directorio contiene scripts de soporte y utilidades.

- `CheckAndDownload.ps1`: Verifica si un componente está instalado y lo descarga si no lo está.
- `CheckGitRepoUpdated.ps1`: Verifica si el repositorio Git está actualizado.
- `GetJsonConfigFile.ps1`: Obtiene el archivo JSON de configuración.
- `Install-IIS.ps1`: Habilita características de IIS necesarias para la instalación.
- `RunEveryInstallersInFolder.ps1`: Ejecuta todos los instaladores de extensiones en una carpeta.
- `SupportFunctions.ps1`: Contiene funciones de soporte reutilizables.

### Scripts Principales

- `CreateLocalConfigFileForCSU.ps1`: Crea un archivo de configuración para el Commerce Scale Unit a partir del archivo de muestra, completando valores que pueden ser recuperados localmente del entorno.
- `CreateLocalConfigFileForHWS.ps1`: Crea un archivo de configuración para el Hardware Station a partir del archivo de muestra, completando valores que pueden ser recuperados localmente del entorno.
- `InstallCSU.ps1`: Orquesta la instalación del Commerce Scale Unit contra el HQ de la misma máquina (OneBox), escribiendo su configuración en la AxDB local.
- `InstallCSU.UDE.ps1`: Instala el Commerce Scale Unit en un CHE contra el HQ de un UDE. Tiene los mismos parámetros y pasos que `InstallCSU.ps1`, salvo la escritura en la AxDB: el HQ del UDE se configura antes y el configuration file se descarga desde ahí. Por defecto usa `ConfigFiles\<hostname>.UDE.CSU.json`.
- `InstallHWS.ps1`: Orquesta la instalación del Hardware Station.
- `UpdateAxDBConfigForCSU.ps1`: Vuelve a aplicar en la AxDB las configuraciones del CSU (telemetría, AadClientIds y perfil de Commerce SDK). Útil después de restaurar un `.bak` de otro entorno sobre la AxDB.
- `UpdateCertificateForCSU.ps1`: Actualiza los certificados para CSU. (Útil cuando se hace una rotación de certificados).

`InstallCSU.ps1` e `InstallCSU.UDE.ps1` aceptan `-jsonFile`, `-DropChannelDatabase` (borra la `RetailChannelDatabase` local antes de instalar), `-skipHostingBundle` y `-skipCheckGitRepoUpdated`, y terminan con el health check del CSU (`DBCheck` y `RealtimeServiceCheck`).

## Instrucciones de Uso

1. **Preparar el archivo de configuración JSON**: 
   - Ejecute `CreateLocalConfigFileForCSU.ps1` o `CreateLocalConfigFileForHWS.ps1` para crear los archivos automáticamente (estos hacen backup de existir un archivo previo).
   - Alternativamente, copie y renombre los archivos `SAMPLE_Config_By_Env_(DuplicateAndRename).CSU.json` o `SAMPLE_Config_By_Env_(DuplicateAndRename).HWS.json` en el directorio `ConfigFiles` con el nombre del entorno (Hostname). Si ya contaba con un archivo previo, pase las configuraciones faltantes desde el backup al nuevo.

2. **Ejecutar el script de instalación**: 
   - Use `InstallCSU.ps1` para instalar el Commerce Scale Unit.
   - Use `InstallCSU.UDE.ps1 -jsonFile <json del UDE>` para instalarlo contra el HQ de un UDE.
   - Use `InstallHWS.ps1` para instalar el Hardware Station.

3. **Scripts de soporte**: 
   - Utilice los scripts en el directorio `Support` para verificar dependencias y actualizar configuraciones según sea necesario.

Para más detalles sobre cada script, consulte los comentarios dentro de cada archivo.

## Instalar un CSU contra el HQ de un UDE

En un UDE no hay acceso a la AxDB, así que la configuración del HQ que `InstallCSU.ps1` escribe por SQL se carga a mano en el HQ del UDE antes de instalar. Probado con los datos de demo de Contoso (tienda Houston, entidad legal USRT).

1. **HQ del UDE, antes de instalar** (en la entidad legal de la tienda):
   - *Microsoft Entra ID applications*: los client IDs de RetailServer, POS y AsyncClient del JSON, con el usuario `RetailServiceAccount`.
   - *Commerce shared parameters > Identity providers*: el proveedor de Microsoft Entra ID con issuer `https://sts.windows.net/<tenantId>/`; debajo, el relying party con el client ID del POS (Public, Worker) y el server resource ID `api://<RetailServerAadClientId>`.
   - *Initialize commerce scheduler* con **Delete existing configuration = Yes**.
   - Un channel database en el data group, con la tienda asignada, y un channel profile con la Retail Server URL del CSU (terminada en `/RetailServer/Commerce`) y la Cloud POS URL.
   - En la tienda: el channel profile, el live channel database y el closing method **Shift**.
   - El worker del POS con la identidad del tenant asociada y permiso para activar dispositivos.
2. **Configuration file:** se descarga desde el channel database y se copia a `ConfigFiles`.
3. **JSON:** `ConfigFiles\<hostname>.UDE.CSU.json` es una copia del `<hostname>.CSU.json` con tres cambios: `CSUChannelConfig` apunta al XML del paso 2, `EnvironmentId` es el del UDE y `AppInsightsInstrumentationKey` queda vacío, porque el XML ya trae las claves del HQ.
4. **Instalación:** `.\InstallCSU.UDE.ps1 -DropChannelDatabase`. Desde una rama que no sea `main`, agregar `-skipCheckGitRepoUpdated`. Termina con el health check del CSU (`DBCheck` y `RealtimeServiceCheck` en Succeeded).
5. **HQ del UDE, después de instalar:** full data sync **9999** sobre el channel database, revisión de las download sessions, el job **1060** si cambió la contraseña del worker y, como control final, una venta desde el POS.

**Problema conocido:** si el scheduler se inicializó con *Delete existing configuration = No*, la subida falla con «RetailUploadTable is defined in Distribution schedule subjob but it does not exist in the database». Se resuelve volviendo a correr *Initialize commerce scheduler* con **Yes** y después el 9999.

---

Este archivo README.md proporciona una visión general de los scripts y su propósito dentro del repositorio. Asegúrese de seguir las instrucciones de uso y adaptar los archivos de configuración según su entorno específico.