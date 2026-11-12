# Application AppKit, sans Xcode : Command Line Tools suffisent.
# Cible OS X 10.11, x86_64 (ARCHS="-arch x86_64 -arch arm64" pour un binaire universel).
CC     = clang
ARCHS ?= -arch x86_64
MIN    = -mmacosx-version-min=10.11
# Les API dépréciées depuis 10.11 restent nécessaires pour cette cible : on ne garde que
# l'erreur sur les API trop récentes.
CFLAGS    = -std=c99 -Wall -Wextra -Werror -O2 $(ARCHS) $(MIN)
OBJCFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-declarations \
            -Werror -Werror=unguarded-availability -O2 $(ARCHS) $(MIN) -I../core

APP  = build/MacScout2007.app
BIN  = $(APP)/Contents/MacOS/MacScout2007
CORE = container gamedb langdb rating shortlist
COBJ = $(CORE:%=build/core/%.o)
SRC  = main.m FMData.m MainWindow.m DetailWindow.m SearchSheet.m CompareWindow.m RatingEditor.m Preferences.m

$(APP): $(BIN) Info.plist
	cp Info.plist $(APP)/Contents/Info.plist
	codesign --force -s - $(APP)

$(BIN): $(SRC) $(wildcard *.h) $(COBJ)
	mkdir -p $(dir $@)
	$(CC) $(OBJCFLAGS) $(SRC) $(COBJ) -framework AppKit -lm -o $@

build/core/%.o: ../core/%.c ../core/fmcore.h ../core/reader.h
	mkdir -p build/core
	$(CC) $(CFLAGS) -c $< -o $@

run: $(APP)
	open $(APP)

# Archive téléchargeable, binaire universel Intel + Apple Silicon : ../dist/MacScout2007-<version>.zip
VERSION = $(shell /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
dist:
	$(MAKE) clean
	$(MAKE) ARCHS="-arch x86_64 -arch arm64"
	mkdir -p ../dist
	rm -f ../dist/MacScout2007-$(VERSION).zip
	ditto -c -k --norsrc --noextattr --keepParent $(APP) ../dist/MacScout2007-$(VERSION).zip

clean:
	rm -rf build

.PHONY: run clean dist
