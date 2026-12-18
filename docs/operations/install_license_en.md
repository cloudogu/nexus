# Install a Nexus license

The Nexus dogu can install a Sonatype Nexus license (`.lic` file) from the dogu configuration.
If the key `license` is set, the dogu uploads the license via the Nexus REST API on every start.

The license file is binary, so it must be stored base64-encoded in the key.

## Set the license

Singlenode:

```shell
etcdctl set /config/nexus/license "$(base64 -w0 sonatype-license.lic)"
```

Multinode:

```shell
base64 -w0 sonatype-license.lic
```

`kubectl edit configmap -n ecosystem nexus-config`
````yaml
    data:
      config.yaml: |
        license: "<output of base64>"
````

Then restart the Nexus dogu.
The dogu log shows ` - Nexus license installed`.
If the installation fails, the dogu still starts and logs a warning with the HTTP status.

## Renew the license

Overwrite the key `license` with the new license and restart the dogu.

## Remove the license

Deleting the key `license` does not uninstall a license that is already installed.
Remove a license in Nexus under *Settings → System → Licensing*.

More information in the [official license documentation](https://help.sonatype.com/en/installing-and-updating-licenses.html).
