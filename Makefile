# =============================================================================
#  BTKissBridge — Bluetooth (BLE + Classic) KISS TNC bridge for AX.25
#  SPDX-License-Identifier: MIT
# -----------------------------------------------------------------------------
#  make                 bin/bt_kiss_bridge, bin/bt_sniffer (+ bin/ble_kiss_bridge link);
#                       or one of them: make bt_kiss_bridge | bt_sniffer
#  make install         to $(PREFIX)/bin (default /usr/local), the monitor script
#                       to ~/.btkissbridge/ (PREFIX=/usr for system installs)
#  make uninstall | clean | deps | help
#  Linux needs libdbus-1-dev and libbluetooth-dev (make deps installs them).
# =============================================================================
CXX      ?= g++
CXXFLAGS ?= -O2
CXXFLAGS += -std=c++11 -Wall -Wextra -Wpedantic -Ilib
UNAME    := $(shell uname)

BUILDDIR = build
BINDIR   = bin
PREFIX  ?= /usr/local
INSTALLDIR = $(PREFIX)/bin

ifeq ($(UNAME), Linux)
    DBUS_CFLAGS    := $(shell pkg-config --cflags dbus-1 2>/dev/null)
    DBUS_LIBS      := $(shell pkg-config --libs   dbus-1 2>/dev/null || echo "-ldbus-1")
    BLE_OBJ         = $(BUILDDIR)/bt_ble_linux.o
    BLE_SYS         = $(DBUS_LIBS) -lpthread
    BLUETOOTH_LIBS  = -lbluetooth
    ifneq ($(filter arm%,$(shell uname -m)),)
        BLUETOOTH_LIBS += -latomic
    endif
    RFCOMM_OBJ      =
else
    DBUS_CFLAGS    :=
    BLE_OBJ         = $(BUILDDIR)/bt_ble_macos.o
    BLE_SYS         = -framework CoreBluetooth -framework Foundation -framework IOKit -framework IOBluetooth -lpthread
    BLUETOOTH_LIBS  =
    RFCOMM_OBJ      = $(BUILDDIR)/bt_rfcomm_macos.o
endif

.PHONY: all clean install uninstall deps help bt_kiss_bridge bt_sniffer ble_kiss_bridge

all: $(BINDIR)/bt_kiss_bridge $(BINDIR)/bt_sniffer $(BINDIR)/ble_kiss_bridge
bt_kiss_bridge: $(BINDIR)/bt_kiss_bridge
bt_sniffer: $(BINDIR)/bt_sniffer
ble_kiss_bridge: $(BINDIR)/ble_kiss_bridge

$(BUILDDIR) $(BINDIR):
	mkdir -p $@

$(BUILDDIR)/bt_ble_linux.o: lib/bt_ble_linux.cpp lib/bt_ble_native.h | $(BUILDDIR)
	$(CXX) $(CXXFLAGS) $(DBUS_CFLAGS) -c -o $@ $<

$(BUILDDIR)/bt_ble_macos.o: lib/bt_ble_macos.mm lib/bt_ble_native.h | $(BUILDDIR)
	$(CXX) $(CXXFLAGS) -fobjc-arc -c -o $@ $<

$(BUILDDIR)/bt_rfcomm_macos.o: lib/bt_rfcomm_macos.mm lib/bt_rfcomm_macos.h | $(BUILDDIR)
	$(CXX) $(CXXFLAGS) -fobjc-arc -c -o $@ $<

$(BINDIR)/bt_kiss_bridge: src/bt_kiss_bridge.cpp lib/ax25dump.hpp $(BLE_OBJ) $(RFCOMM_OBJ) | $(BINDIR)
	$(CXX) $(CXXFLAGS) $(DBUS_CFLAGS) -o $@ $< $(BLE_OBJ) $(RFCOMM_OBJ) $(BLE_SYS) $(BLUETOOTH_LIBS)

# The name it had before Classic Bluetooth was added.
$(BINDIR)/ble_kiss_bridge: $(BINDIR)/bt_kiss_bridge
	ln -sf bt_kiss_bridge $@

$(BINDIR)/bt_sniffer: src/bt_sniffer.cpp lib/ax25dump.hpp | $(BINDIR)
	$(CXX) $(CXXFLAGS) -o $@ $< -lutil 2>/dev/null || $(CXX) $(CXXFLAGS) -o $@ $<

install: all
	install -d $(INSTALLDIR)
	install -m 755 $(BINDIR)/bt_kiss_bridge $(INSTALLDIR)/bt_kiss_bridge
	install -m 755 $(BINDIR)/bt_sniffer     $(INSTALLDIR)/bt_sniffer
	ln -sf bt_kiss_bridge $(INSTALLDIR)/ble_kiss_bridge
	@mkdir -p $(HOME)/.btkissbridge
	@cp etc/ble_kiss_monitor.py $(HOME)/.btkissbridge/ble_kiss_monitor.py
	@echo "Installed to $(INSTALLDIR); monitor script in ~/.btkissbridge/"

uninstall:
	rm -f $(INSTALLDIR)/bt_kiss_bridge $(INSTALLDIR)/bt_sniffer $(INSTALLDIR)/ble_kiss_bridge

clean:
	rm -rf $(BUILDDIR) $(BINDIR)

deps:
ifeq ($(UNAME), Darwin)
	@xcode-select -p >/dev/null 2>&1 || xcode-select --install
	@echo "macOS: Xcode Command Line Tools are all it needs (CoreBluetooth and IOBluetooth come with the system)."
else
	@if command -v apt-get >/dev/null 2>&1; then sudo apt-get install -y build-essential pkg-config libdbus-1-dev libbluetooth-dev; \
	elif command -v dnf >/dev/null 2>&1; then sudo dnf install -y gcc-c++ make pkgconf dbus-devel bluez-libs-devel; \
	elif command -v pacman >/dev/null 2>&1; then sudo pacman -S --needed base-devel pkgconf dbus bluez-libs; \
	else echo "Install a C++11 compiler, pkg-config, the D-Bus and BlueZ development packages."; fi
endif

help:
	@echo "Targets: all (default), bt_kiss_bridge, bt_sniffer, ble_kiss_bridge, install [PREFIX=/usr], uninstall, clean, deps, help"
	@echo "  bin/bt_kiss_bridge   Bluetooth (BLE + Classic) KISS TNC bridge to a PTY or TCP"
	@echo "  bin/bt_sniffer       transparent KISS tap between the bridge and a client"
	@echo "  bin/ble_kiss_bridge  the old name (a link)"
