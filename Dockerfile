FROM registry.cloudogu.com/official/java:21.0.13-3 AS builder
LABEL maintainer="hello@cloudogu.com" \
    NAME="official/nexus" \
    VERSION="3.98.3-1"

WORKDIR /build

# The version of nexus to install
ENV NEXUS_VERSION=3.98.6-01 \
    TINI_VERSION=0.19.0 \
    NEXUS_CLAIM_VERSION=1.1.5 \
    NEXUS_CARP_VERSION=1.7.1 \
    NEXUS_SCRIPTING_VERSION=0.3.3 \
    SHIRO_VERSION=1.13.0 \
    NEXUS_BUILD_DIR=/build/opt/sonatype/nexus \
    BUILD_BIN_DIR=/build/usr/bin \
    SHA256_TINI="c5b0666b4cb676901f90dfcb37106783c5fe2077b04590973b885950611b30ee" \
    SHA256_NEXUS_TAR="678b0eccf518915a30db208dc165fd570b876026036d2d33c45fdc4dc41276f0" \
    SHA256_NEXUS_CLAIM="23bd980a8b24a60d4278fe73059e6648b3147457f885fd4f1cb00f00c4d0af6a" \
    SHA256_NEXUS_SCRIPTING="d41e68e2e2cbbc3a61701e5b225e25efc05cea1ebdc34b1deab67a7a2ce05494" \
    SHA256_NEXUS_CARP="7772aa7684c2d7492a99877bf9ed35e9070626958019da16382c8849690c301b" \
    SHA256_SHIRO_HASHER="b70187fa4281ac446e7d868c8558e637586bb1da9e11f7899c634211dfe235d5"

# Snapshot of the bin/nexus.vmoptions shipped by Sonatype for NEXUS_VERSION. The dogu replaces that file
# (setNexusVmoptionsAndProperties in resources/util.sh), so options Sonatype adds would silently be lost and
# features needing them would only fail at runtime. The build below fails as soon as the shipped file differs.
# Stored outside /build so it does not end up in the final image.
COPY sonatype/nexus.vmoptions /nexus.vmoptions.sonatype

RUN set -o errexit \
  && set -o nounset \
  && set -o pipefail \
  && apk update \
  && apk upgrade \
  && apk add curl \
  && mkdir -p ${BUILD_BIN_DIR} \
  # install tini \
  && curl --fail --silent --location --retry 3 -o ${BUILD_BIN_DIR}/tini \
    https://github.com/krallin/tini/releases/download/v${TINI_VERSION}/tini-static-amd64 \
  && echo "${SHA256_TINI} *${BUILD_BIN_DIR}/tini" | sha256sum -c - \
  && chmod +x ${BUILD_BIN_DIR}/tini \
  # install nexus \
  && mkdir -p ${NEXUS_BUILD_DIR} \
  && curl --fail --silent --location --retry 3 -o nexus.tar.gz \
    https://download.sonatype.com/nexus/3/nexus-${NEXUS_VERSION}-linux-x86_64.tar.gz \
  && echo "${SHA256_NEXUS_TAR} *nexus.tar.gz" | sha256sum -c - \
  && tar -xf nexus.tar.gz -C /tmp nexus-${NEXUS_VERSION} \
  && mv /tmp/nexus-${NEXUS_VERSION}/* ${NEXUS_BUILD_DIR}/ \
  # check the shipped nexus.vmoptions against the snapshot \
  && { diff -u /nexus.vmoptions.sonatype ${NEXUS_BUILD_DIR}/bin/nexus.vmoptions \
    || { echo "ERROR: Sonatype changed bin/nexus.vmoptions (diff above). Take over new options in setNexusVmoptionsAndProperties (resources/util.sh), then copy the new file to sonatype/nexus.vmoptions."; exit 1; }; } \
  # install nexus-claim \
  && curl --fail --silent --location --retry 3 -o nexus-claim.tar.gz \
    https://github.com/cloudogu/nexus-claim/releases/download/v${NEXUS_CLAIM_VERSION}/nexus-claim-${NEXUS_CLAIM_VERSION}.tar.gz \
  && echo "${SHA256_NEXUS_CLAIM} *nexus-claim.tar.gz" | sha256sum -c - \
  && tar -xf nexus-claim.tar.gz -C ${BUILD_BIN_DIR} \
  && curl --fail --silent --location --retry 3 -o nexus-scripting.tar.gz \
    https://github.com/cloudogu/nexus-scripting/releases/download/v${NEXUS_SCRIPTING_VERSION}/nexus-scripting-${NEXUS_SCRIPTING_VERSION}.tar.gz \
  && echo "${SHA256_NEXUS_SCRIPTING} *nexus-scripting.tar.gz" | sha256sum -c - \
  && tar -xf nexus-scripting.tar.gz -C ${BUILD_BIN_DIR} \
  && curl --fail --silent --location --retry 3 -o nexus-carp.tar.gz \
    https://github.com/cloudogu/nexus-carp/releases/download/v${NEXUS_CARP_VERSION}/nexus-carp-${NEXUS_CARP_VERSION}.tar.gz \
  && echo "${SHA256_NEXUS_CARP} *nexus-carp.tar.gz" | sha256sum -c - \
  && tar -xf nexus-carp.tar.gz -C ${BUILD_BIN_DIR} \
  && apk add maven \
  && mvn dependency:get -DgroupId=org.apache.shiro.tools -DartifactId=shiro-tools-hasher -Dclassifier=cli -Dversion=${SHIRO_VERSION} \
  && cp /root/.m2/repository/org/apache/shiro/tools/shiro-tools-hasher/${SHIRO_VERSION}/shiro-tools-hasher-${SHIRO_VERSION}-cli.jar /build/shiro-tools-hasher.jar \
  && echo "${SHA256_SHIRO_HASHER}  /build/shiro-tools-hasher.jar" | sha256sum -c -

FROM registry.cloudogu.com/official/java:21.0.13-3

# INSTALL4J_JAVA_HOME_OVERRIDE: Nexus uses their own jdk by default
ENV SERVICE_TAGS=webapp \
    SERVICE_ADDITIONAL_SERVICES='[{"name": "docker-registry", "port": 8082, "location": "v2", "pass": "nexus/repository/docker-registry/v2/"}]' \
    NEXUS_WORKDIR=/opt/sonatype/nexus \
    NEXUS_SERVER="http://localhost:8081/nexus" \
    DOGU_RESOURCE_DIR="/" \
    INSTALL4J_JAVA_HOME_OVERRIDE=/usr/lib/jvm/java-21-openjdk

COPY --from=builder /build /
COPY resources /

WORKDIR ${NEXUS_WORKDIR}

RUN set -o errexit \
  && set -o nounset \
  && set -o pipefail \
  && apk update \
  && apk upgrade \
  && apk add --no-cache curl postgresql17-client \
  # add nexus user and group \
  && addgroup -S -g 1000 nexus \
  && adduser -S -h /var/lib/nexus -s /bin/bash -G nexus -u 1000 nexus \
  && chown -R nexus:nexus ${NEXUS_WORKDIR} \
  && chmod -R 770 ${NEXUS_WORKDIR} \
  && chown -R nexus:nexus /etc/carp /startup.sh /claim.sh /opt/sonatype /*.tpl /create-sa.sh /util.sh /nexus_api.sh /remove-sa.sh /shiro-tools-hasher.jar

VOLUME /var/lib/nexus
EXPOSE 8082

HEALTHCHECK CMD doguctl healthy nexus || exit 1

ENTRYPOINT [ "/usr/bin/tini", "--" ]
CMD ["/pre-startup.sh"]
