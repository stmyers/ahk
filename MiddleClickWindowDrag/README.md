# Middle-Click Window Drag

An AutoHotkey v2 script that lets you grab and drag any window from anywhere inside it by holding the middle mouse button (similar to Hammerspoon on macOS), while preserving standard middle-click behavior (closing browser tabs, opening links in new tabs, etc.).

## Usage

- **Hold & Drag Middle Mouse Button**: Moves the window under the cursor without needing to grab its title bar.
- **Quick Middle Click**: Passes through as a normal middle click as long as the cursor moves less than `DragThreshold` pixels.

## Configuration

Edit the settings at the top of `MiddleClickWindowDrag.ahk`:

- `DragThreshold := 5` — Movement in pixels before a middle click is treated as a window drag.
- `DragMaximized := false` — Set to `true` to allow restoring and dragging maximized windows.
- `IgnoredProcesses` — Add process names (e.g., `"blender.exe"`, `"Figma.exe"`) where native middle-click-drag should pass through untouched.
