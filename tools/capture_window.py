import argparse
import ctypes
import json
from pathlib import Path
import subprocess
import sys
import time
import uuid


def session_id():
    value = ctypes.c_uint()
    if not ctypes.windll.kernel32.ProcessIdToSessionId(__import__("os").getpid(), ctypes.byref(value)):
        raise OSError("Cannot determine desktop session")
    return value.value


def capture(pid, output):
    from PIL import Image, ImageGrab, ImageStat
    import win32con
    import win32gui
    import win32process
    import win32ui
    from ctypes import wintypes

    ctypes.windll.user32.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
    print_window = ctypes.windll.user32.PrintWindow
    print_window.argtypes = [wintypes.HWND, wintypes.HDC, wintypes.UINT]
    print_window.restype = wintypes.BOOL

    windows = []

    def collect(handle, _):
        if win32process.GetWindowThreadProcessId(handle)[1] != pid or not win32gui.IsWindowVisible(handle):
            return
        left, top, right, bottom = win32gui.GetClientRect(handle)
        if right - left >= 200 and bottom - top >= 150:
            windows.append(((right - left) * (bottom - top), handle))

    win32gui.EnumWindows(collect, None)
    if not windows:
        raise RuntimeError("No visible window for the verified Roblox process in the interactive desktop")
    handle = max(windows)[1]
    if win32gui.IsIconic(handle):
        raise RuntimeError("The Roblox window is minimized; refusing to capture another application behind it")
    left, top, right, bottom = win32gui.GetClientRect(handle)
    width, height = right - left, bottom - top
    origin = win32gui.ClientToScreen(handle, (0, 0))
    source_dc = win32gui.GetWindowDC(handle)
    dc = win32ui.CreateDCFromHandle(source_dc)
    memory_dc = dc.CreateCompatibleDC()
    bitmap = win32ui.CreateBitmap()
    bitmap.CreateCompatibleBitmap(dc, width, height)
    memory_dc.SelectObject(bitmap)
    method = "PrintWindow"
    try:
        ok = print_window(handle, memory_dc.GetSafeHdc(), 3)
        info, bits = bitmap.GetInfo(), bitmap.GetBitmapBits(True)
        image = Image.frombuffer("RGB", (info["bmWidth"], info["bmHeight"]), bits, "raw", "BGRX", 0, 1)
        if not ok or max(ImageStat.Stat(image).stddev) < 1:
            if win32gui.GetAncestor(win32gui.GetForegroundWindow(), 2) != handle:
                raise RuntimeError("GPU capture is blank and Roblox is not foreground; refusing a desktop fallback")
            image = ImageGrab.grab(bbox=(origin[0], origin[1], origin[0] + width, origin[1] + height), all_screens=True)
            method = "ScreenClientCrop"
        output.parent.mkdir(parents=True, exist_ok=True)
        image.save(output)
    finally:
        win32gui.DeleteObject(bitmap.GetHandle())
        memory_dc.DeleteDC()
        dc.DeleteDC()
        win32gui.ReleaseDC(handle, source_dc)
    return {"Passed": True, "Screenshot": str(output), "Width": width, "Height": height, "Method": method, "Session": session_id(), "Window": handle, "ClientOrigin": list(origin)}


def interactive_capture(pid, output):
    import psutil
    import win32com.client

    scheduler = win32com.client.Dispatch("Schedule.Service")
    scheduler.Connect()
    folder = scheduler.GetFolder("\\")
    task = scheduler.NewTask(0)
    task.RegistrationInfo.Description = "One-shot user-requested Roblox component UI screenshot"
    task.Principal.UserId = psutil.Process(pid).username()
    task.Principal.LogonType = 3
    task.Principal.RunLevel = 0
    task.Settings.Enabled = True
    task.Settings.Hidden = True
    task.Settings.AllowDemandStart = True
    task.Settings.DisallowStartIfOnBatteries = False
    task.Settings.StopIfGoingOnBatteries = False
    task.Settings.ExecutionTimeLimit = "PT30S"
    action = task.Actions.Create(0)
    interpreter = Path(sys.executable).with_name("pythonw.exe")
    if not interpreter.is_file():
        raise RuntimeError("The existing Python installation has no windowless interpreter")
    action.Path = str(interpreter)
    action.Arguments = subprocess.list2cmdline([str(Path(__file__).resolve()), "--pid", str(pid), "--output", str(output), "--direct"])
    action.WorkingDirectory = str(Path(__file__).resolve().parents[1])
    name = "PonchoCapture-" + uuid.uuid4().hex[:12]
    registered = folder.RegisterTaskDefinition(name, task, 6, None, None, 3)
    result = output.with_suffix(".json")
    try:
        registered.Run(None)
        deadline = time.monotonic() + 35
        while time.monotonic() < deadline:
            if result.is_file():
                try:
                    return json.loads(result.read_text(encoding="utf-8"))
                except (OSError, json.JSONDecodeError):
                    pass
            time.sleep(0.2)
        raise RuntimeError("Interactive capture did not produce a result within 35 seconds")
    finally:
        folder.DeleteTask(name, 0)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pid", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--direct", action="store_true")
    options = parser.parse_args()
    output = options.output.resolve()
    if output.exists() or output.with_suffix(".json").exists():
        raise SystemExit("Use a fresh screenshot path")
    try:
        result = capture(options.pid, output) if options.direct or session_id() != 0 else interactive_capture(options.pid, output)
    except Exception as error:
        result = {"Passed": False, "Error": str(error), "Session": session_id()}
    if options.direct:
        output.parent.mkdir(parents=True, exist_ok=True)
        output.with_suffix(".json").write_text(json.dumps(result), encoding="utf-8")
    else:
        print(json.dumps(result))
    raise SystemExit(0 if result["Passed"] else 1)


if __name__ == "__main__":
    main()
