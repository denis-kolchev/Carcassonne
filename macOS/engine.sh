#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
classes="$1"
shift
mkdir -p "$classes"
/usr/bin/javac --release 25 -encoding UTF-8 -d "$classes" -sourcepath src/main/java src/main/java/carcassonne/control/SwiftBridge.java
exec /usr/bin/java -Djava.awt.headless=true -cp "$classes:src/main/resources" carcassonne.control.SwiftBridge "$@"
