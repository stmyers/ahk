#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================================================
; Middle-Click Window Drag (Hammerspoon-style + Edge/Corner Snap)
; - Hold & drag Middle Mouse Button anywhere on a window to move it.
; - Drag to screen edges or corners to snap (halves, quarters, maximize).
; - Quick Middle Click still works normally (close tabs, open links, etc.).
; ==============================================================================

CoordMode "Mouse", "Screen"
SetWinDelay -1

; --- Tuning ---
DragThreshold := 5       ; Pixels of movement before a click becomes a drag
DragMaximized := false   ; Set to true to allow un-maximizing & dragging maximized windows
SnapEnabled := true      ; Snap to monitor edges/corners when releasing near them
SnapMargin := 16         ; Distance (px) from monitor edge to trigger snap
CornerZone := 80         ; Distance (px) from corner along an edge to trigger quarter-snap

; Windows/classes that should never be dragged
IgnoredClasses := Map(
    "Progman", true,
    "WorkerW", true,
    "Shell_TrayWnd", true,
    "Shell_SecondaryTrayWnd", true
)

; Processes where native middle-click-drag should pass through untouched (e.g., 3D/design apps)
IgnoredProcesses := Map(
    ; "blender.exe", true,
    ; "Figma.exe", true,
)

; Translucent snap preview overlay
SnapPreview := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000")
SnapPreview.BackColor := "0x0078D4"
SnapPreviewVisible := false

$MButton:: {
    MouseGetPos(&startX, &startY, &winId)

    if !winId {
        Send "{Blind}{MButton Down}"
        KeyWait "MButton"
        Send "{Blind}{MButton Up}"
        return
    }

    winClass := WinGetClass(winId)
    winProc := WinGetProcessName(winId)

    if IgnoredClasses.Has(winClass) || IgnoredProcesses.Has(winProc) {
        Send "{Blind}{MButton Down}"
        KeyWait "MButton"
        Send "{Blind}{MButton Up}"
        return
    }

    dragging := false
    origWinX := 0
    origWinY := 0
    lastX := startX
    lastY := startY
    pendingSnap := ""

    DllCall("winmm\timeBeginPeriod", "UInt", 1)
    try {
        while GetKeyState("MButton", "P") {
            MouseGetPos(&curX, &curY)

            if !dragging {
                if (Abs(curX - startX) >= DragThreshold || Abs(curY - startY) >= DragThreshold) {
                    if (WinGetMinMax(winId) = 1) {
                        if !DragMaximized {
                            Send "{Blind}{MButton Down}"
                            KeyWait "MButton"
                            Send "{Blind}{MButton Up}"
                            return
                        }
                        WinRestore(winId)
                    }

                    WinActivate(winId)
                    WinGetPos(&origWinX, &origWinY, , , winId)
                    startX := curX
                    startY := curY
                    lastX := curX
                    lastY := curY
                    dragging := true
                }
            } else if (curX != lastX || curY != lastY) {
                ; SWP_NOSIZE (0x1) | SWP_NOZORDER (0x4) | SWP_NOACTIVATE (0x10) | SWP_ASYNCWINDOWPOS (0x4000) = 0x4015
                DllCall("SetWindowPos", "Ptr", winId, "Ptr", 0
                    , "Int", origWinX + (curX - startX)
                    , "Int", origWinY + (curY - startY)
                    , "Int", 0, "Int", 0, "UInt", 0x4015)
                lastX := curX
                lastY := curY

                if SnapEnabled {
                    pendingSnap := UpdateSnapPreview(curX, curY)
                }
            }

            Sleep 4
        }
    } finally {
        DllCall("winmm\timeEndPeriod", "UInt", 1)
        HideSnapPreview()
    }

    if dragging {
        if (SnapEnabled && IsObject(pendingSnap)) {
            if (pendingSnap.action = "maximize") {
                WinMaximize(winId)
            } else {
                WinMove(pendingSnap.x, pendingSnap.y, pendingSnap.w, pendingSnap.h, winId)
            }
        }
    } else {
        Click "Middle"
    }
}

GetMonitorWorkAreaAt(x, y) {
    count := MonitorGetCount()
    loop count {
        MonitorGet(A_Index, &mL, &mT, &mR, &mB)
        if (x >= mL && x < mR && y >= mT && y < mB) {
            MonitorGetWorkArea(A_Index, &wL, &wT, &wR, &wB)
            return { left: wL, top: wT, right: wR, bottom: wB }
        }
    }
    MonitorGetWorkArea(MonitorGetPrimary(), &wL, &wT, &wR, &wB)
    return { left: wL, top: wT, right: wR, bottom: wB }
}

UpdateSnapPreview(curX, curY) {
    global SnapMargin, CornerZone, SnapPreview, SnapPreviewVisible

    wa := GetMonitorWorkAreaAt(curX, curY)
    w := wa.right - wa.left
    h := wa.bottom - wa.top
    halfW := w // 2
    halfH := h // 2

    nearLeft := (curX - wa.left) <= SnapMargin
    nearRight := (wa.right - curX) <= SnapMargin
    nearTop := (curY - wa.top) <= SnapMargin
    nearBottom := (wa.bottom - curY) <= SnapMargin

    inTopCorner := (curY - wa.top) <= CornerZone
    inBottomCorner := (wa.bottom - curY) <= CornerZone
    inLeftCorner := (curX - wa.left) <= CornerZone
    inRightCorner := (wa.right - curX) <= CornerZone

    snap := ""

    if (nearLeft && inTopCorner) || (nearTop && inLeftCorner) {
        snap := { action: "rect", x: wa.left, y: wa.top, w: halfW, h: halfH }
    } else if (nearRight && inTopCorner) || (nearTop && inRightCorner) {
        snap := { action: "rect", x: wa.left + halfW, y: wa.top, w: w - halfW, h: halfH }
    } else if (nearLeft && inBottomCorner) || (nearBottom && inLeftCorner) {
        snap := { action: "rect", x: wa.left, y: wa.top + halfH, w: halfW, h: h - halfH }
    } else if (nearRight && inBottomCorner) || (nearBottom && inRightCorner) {
        snap := { action: "rect", x: wa.left + halfW, y: wa.top + halfH, w: w - halfW, h: h - halfH }
    } else if nearLeft {
        snap := { action: "rect", x: wa.left, y: wa.top, w: halfW, h: h }
    } else if nearRight {
        snap := { action: "rect", x: wa.left + halfW, y: wa.top, w: w - halfW, h: h }
    } else if nearTop {
        snap := { action: "maximize", x: wa.left, y: wa.top, w: w, h: h }
    }

    if IsObject(snap) {
        SnapPreview.Show("NoActivate x" snap.x " y" snap.y " w" snap.w " h" snap.h)
        WinSetTransparent(75, SnapPreview.Hwnd)
        SnapPreviewVisible := true
        return snap
    }

    HideSnapPreview()
    return ""
}

HideSnapPreview() {
    global SnapPreview, SnapPreviewVisible
    if SnapPreviewVisible {
        SnapPreview.Hide()
        SnapPreviewVisible := false
    }
}
