# Nexus-Lizenz einspielen

Das Nexus-Dogu kann eine Sonatype-Nexus-Lizenz (`.lic`-Datei) aus der Dogu-Konfiguration einspielen.
Ist der Schlüssel `license` gesetzt, lädt das Dogu die Lizenz bei jedem Start über die Nexus-REST-API hoch.

Die Lizenzdatei ist binär und muss deshalb base64-kodiert im Schlüssel abgelegt werden.

## Lizenz setzen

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
        license: "<Ausgabe von base64>"
````

Anschließend das Nexus-Dogu neu starten.
Im Log des Dogus erscheint ` - Nexus license installed`.
Schlägt das Einspielen fehl, startet das Dogu trotzdem und schreibt eine Warnung mit dem HTTP-Status ins Log.

## Lizenz erneuern

Den Schlüssel `license` mit der neuen Lizenz überschreiben und das Dogu neu starten.

## Lizenz entfernen

Das Löschen des Schlüssels `license` deinstalliert keine bereits eingespielte Lizenz.
Eine Lizenz wird in Nexus unter *Settings → System → Licensing* entfernt.

Mehr Informationen in der [offiziellen Lizenz-Dokumentation](https://help.sonatype.com/en/installing-and-updating-licenses.html).
