"""Trial between two throwaway Windows machines: one is helped, the other helps.
Usage: python essai.py helped|helper [number]. Screenshots and result go to ./shots."""
import os, re, subprocess, sys, time
from pathlib import Path
import pyautogui
import pyperclip
from pywinauto import Desktop

pyautogui.FAILSAFE = False
shots = Path("shots"); shots.mkdir(exist_ok=True)
start = time.time()
TEXT = "kayzen 123"


def shot(name):
    pyautogui.screenshot(str(shots / f"{int(time.time() - start):04d}-{name}.png"))


def say(*a):
    print(f"[{time.time() - start:.0f}s]", *a, flush=True)


def number():
    """Clicks "Copy the number", then reads the clipboard."""
    if not click("Copy the number"):
        pyautogui.click(190, 387)
    time.sleep(1)
    n = re.sub(r"\D", "", pyperclip.paste())
    return n if len(n) == 9 else None


def click(name):
    """Clicks a button found by its accessible name, like a person would: with the mouse."""
    for w in Desktop(backend="uia").windows():
        try:
            if "kayzen" not in (w.window_text() + w.class_name()).lower() and "FLUTTER" not in w.class_name():
                continue
            for e in w.descendants():
                if e.window_text().strip().split("\n")[0] == name:
                    r = e.rectangle().mid_point()
                    pyautogui.click(r.x, r.y)
                    return True
        except Exception as e:
            say("window skipped:", e)
    return False


def helped():
    subprocess.Popen(["KayzenRemote.exe"])
    n = None
    for _ in range(12):
        time.sleep(5)
        n = number()
        if n:
            break
    say("number", n)
    shot("ready")
    assert n, "no number"
    Path("number.txt").write_text(n)


def accept():
    subprocess.Popen(["notepad.exe"])
    accepted = False
    typed = False
    end = time.time() + 420
    while time.time() < end:
        if not accepted and click("Accept"):
            accepted = True
            say("clicked Accept")
            # The program refuses remote clicks on its own window, so Notepad goes in front.
            note = Desktop(backend="win32").window(class_name="Notepad")
            note.move_window(40, 60, 560, 500)
            note.set_focus()
        shot("helped")
        if accepted:
            note = Desktop(backend="win32").windows(class_name="Notepad")
            if note and TEXT in note[0].children()[0].window_text():
                say("text typed from the other computer received")
                typed = True
                for _ in range(12):
                    time.sleep(5); shot("helped-after")
                break
        time.sleep(4)
    assert accepted, "request never shown or not clicked"
    assert typed, "text from the other computer never received"


def helper(n):
    subprocess.Popen(["KayzenRemote.exe"])
    time.sleep(25)
    subprocess.run(["taskkill", "/F", "/IM", "KayzenRemote.exe"])
    time.sleep(3)
    exe = Path(os.environ["LOCALAPPDATA"]) / "kayzenremote" / "KayzenRemote.exe"
    subprocess.Popen([str(exe), "--connect", n])
    for _ in range(9):
        time.sleep(5); shot("helper")
    pyautogui.click(300, 350)
    time.sleep(2)
    pyautogui.write(TEXT, interval=0.1)
    time.sleep(6); shot("helper-typed")
    for name in ("Send a file", "End"):
        say(name, "clicked" if click(name) else "NOT FOUND")
        time.sleep(8); shot("helper-" + name.replace(" ", "-"))


{"helped": helped, "accept": accept, "helper": lambda: helper(sys.argv[2])}[sys.argv[1]]()
