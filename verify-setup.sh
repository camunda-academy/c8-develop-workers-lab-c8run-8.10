#!/usr/bin/env bash
# Camunda 8.10 training: verifies Java, Maven, dependency download, build and the connection to a
# locally running Camunda 8 Run. Does not start C8 Run. Start it first.
# Usage: bash verify-setup.sh
cd "$(dirname "$0")" || exit 1

LOG="$PWD/verify-setup.log"
TMPOUT="$(mktemp)"
FAILED=0
JAR="target/worker-application-1.0.0.jar"
trap 'rm -f "$TMPOUT"' EXIT

echo "Camunda 8.10 setup check, $(date)" > "$LOG"
echo
echo "Camunda 8.10 setup check"
echo "========================"
echo "Details are written to verify-setup.log"

pass() { echo "  [PASS] $1"; echo "[PASS] $1" >> "$LOG"; }
fail() { FAILED=1; echo "  [FAIL] $1"; echo "[FAIL] $1" >> "$LOG"; }
skip() { echo "  [SKIP] $1"; echo "[SKIP] $1" >> "$LOG"; }
tail_log() { echo "  Last lines of the log:"; tail -n 12 "$LOG" | sed 's/^/    /'; }

# ---------------------------------------------------------------- 1 Java
echo
echo "[1/5] Java 21 or newer and JAVA_HOME"
JAVA_OK=0
if ! command -v java >/dev/null 2>&1; then
  fail "Java was not found. Install a JDK 21 or newer and open a NEW terminal window."
else
  JV="$(java -version 2>&1 | grep -i 'version' | head -n 1 | sed -nE 's/.*"([0-9][^"]*)".*/\1/p')"
  JMAJ="${JV%%.*}"
  if [ -z "$JV" ]; then
    fail "Java does not run (on macOS this means no JDK is installed). Install a JDK 21 or newer and open a NEW terminal window."
  elif ! [[ "$JMAJ" =~ ^[0-9]+$ ]] || [ "$JMAJ" -lt 21 ]; then
    fail "Java $JV found. Java 21 or newer is needed."
  else
    pass "Java $JV"
    if [ -z "${JAVA_HOME:-}" ]; then
      fail "JAVA_HOME is not set. Set it to your JDK folder and open a NEW terminal window."
    elif [ ! -x "$JAVA_HOME/bin/java" ]; then
      fail "JAVA_HOME points to a folder without bin/java: $JAVA_HOME"
    else
      HV="$("$JAVA_HOME/bin/java" -version 2>&1 | grep -i 'version' | head -n 1 | sed -nE 's/.*"([0-9][^"]*)".*/\1/p')"
      HMAJ="${HV%%.*}"
      if [ -z "$HV" ]; then
        fail "The Java in JAVA_HOME does not run: $JAVA_HOME"
      elif ! [[ "$HMAJ" =~ ^[0-9]+$ ]] || [ "$HMAJ" -lt 21 ]; then
        fail "JAVA_HOME points to Java $HV, but 21 or newer is needed: $JAVA_HOME"
      else
        pass "JAVA_HOME = $JAVA_HOME (Java $HV)"
        JAVA_OK=1
      fi
    fi
  fi
fi

# ---------------------------------------------------------------- 2 Maven
echo
echo "[2/5] Maven (Maven wrapper, downloads Maven on first run)"
MVN_OK=0
if [ "$JAVA_OK" = 0 ]; then
  skip "Skipped, fix the Java check first."
else
  if sh ./mvnw -B -v > "$TMPOUT" 2>&1; then
    cat "$TMPOUT" >> "$LOG"
    pass "$(grep '^Apache Maven' "$TMPOUT" | head -n 1)"
    MVN_OK=1
  else
    cat "$TMPOUT" >> "$LOG"
    fail "Maven could not start. Check your internet or proxy access to repo.maven.apache.org."
    tail_log
  fi
fi

# ---------------------------------------------------------------- 3 Build
echo
echo "[3/5] Dependencies and build (first run can take a few minutes)"
BUILD_OK=0
if [ "$MVN_OK" = 0 ]; then
  skip "Skipped, fix the Maven check first."
else
  if sh ./mvnw -B clean verify >> "$LOG" 2>&1; then
    pass "Dependencies resolved, project built"
    BUILD_OK=1
  else
    fail "Build failed. Dependencies could not be downloaded or the build broke."
    tail_log
  fi
fi

# ---------------------------------------------------------------- 4 C8 Run
echo
echo "[4/5] Camunda 8 Run 8.10 reachable on localhost:8080"
C8_OK=0
if ! command -v curl >/dev/null 2>&1; then
  fail "curl was not found. Please install curl."
elif ! curl -s -S --max-time 10 http://localhost:8080/v2/topology > "$TMPOUT" 2>> "$LOG"; then
  fail "Camunda 8 Run is not reachable. Start it, wait 1-3 minutes, then run this check again."
else
  cat "$TMPOUT" >> "$LOG"
  if grep -Eq '"gatewayVersion" ?: ?"8\.10\.' "$TMPOUT"; then
    pass "Cluster answers, gateway version 8.10.x"
    C8_OK=1
  else
    fail "Something answers on port 8080 but it is not Camunda 8.10. Check your C8 Run version."
  fi
fi

# ---------------------------------------------------------------- 5 Round trip
echo
echo "[5/5] Round trip: deploy a test process, start it, let a worker complete it"
if [ "$BUILD_OK" = 0 ]; then
  skip "Skipped, fix the build check first."
elif [ "$C8_OK" = 0 ]; then
  skip "Skipped, fix the Camunda 8 Run check first."
else
  if java -jar "$JAR" --spring.profiles.active=setup-check > "$TMPOUT" 2>&1; then
    cat "$TMPOUT" >> "$LOG"
    pass "Process deployed, instance completed by the job worker"
  else
    cat "$TMPOUT" >> "$LOG"
    fail "The test process did not run through."
    grep 'SETUP-CHECK' "$TMPOUT"
    tail_log
  fi
fi

# ---------------------------------------------------------------- summary
echo
echo "========================"
if [ "$FAILED" = 0 ]; then
  echo "ALL CHECKS PASSED. Your machine is ready for the training."
  echo "ALL CHECKS PASSED" >> "$LOG"
else
  echo "SOME CHECKS FAILED. See the hints above. If you cannot fix it, please"
  echo "contact your trainer before the training."
  echo "SOME CHECKS FAILED" >> "$LOG"
fi
exit "$FAILED"
