"""Trial between two throwaway Windows machines: one is helped, the other helps.
Usage: python essai.py helped|helper [number]. Screenshots and result go to ./shots."""
import ctypes, os, re, subprocess, sys, time
from pathlib import Path
import pyautogui
import pyperclip
from pywinauto import Desktop

pyautogui.FAILSAFE = False
shots = Path("shots"); shots.mkdir(exist_ok=True)
start = time.time()
TEXT = "kayzen 123"
MESSAGE = "bonjour 456"
FILE = "a-kayzen-essai.txt"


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


def elements():
    for w in Desktop(backend="uia").windows():
        try:
            about = (w.window_text() + w.class_name()).lower()
            if "flutter" in about or "kayzen" in about:
                for e in w.descendants():
                    yield e.window_text().strip(), e
        except Exception as e:
            say("window skipped:", e)


def click(name, last=False):
    """Clicks a button found by its accessible name, like a person would: with the mouse."""
    found = [e for t, e in elements() if name in t.split("\n") or t.startswith(name + ".")]
    if not found:
        return False
    p = found[-1 if last else 0].rectangle().mid_point()
    pyautogui.click(p.x, p.y)
    return True


def names():
    return [t.replace("\n", " / ") for t, _ in elements() if t]


def keys(text):
    """Presses keys with their position on the keyboard, as a real keyboard does (pyautogui leaves it out)."""
    u = ctypes.windll.user32
    for c in text:
        vk = u.VkKeyScanW(ord(c)) & 0xFF
        for up in (0, 2):
            u.keybd_event(vk, u.MapVirtualKeyW(vk, 0), up, 0)
            time.sleep(0.05)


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
    time.sleep(3)
    Desktop(backend="win32").window(class_name="Notepad").move_window(40, 5, 560, 500)
    done = set()
    end = time.time() + 400

    def ok(step):
        if step not in done:
            done.add(step); say("OK", step); shot("OK-" + step)

    while time.time() < end:
        if click("Accept"):
            ok("accepted")
            time.sleep(2)
            # The program refuses remote clicks on its own window: Notepad goes in front.
            pyautogui.click(250, 20)
        shot("helped")
        note = Desktop(backend="win32").windows(class_name="Notepad")
        if note and TEXT in note[0].children()[0].window_text():
            ok("typed")
        if [f for f in [Path.home() / FILE, *Path.home().glob("*/" + FILE)] if f.exists() and f.read_text() == TEXT]:
            ok("file")
            # The person who is helped ends everything, one click per window tab.
            if click("Stop"):
                ok("stopped")
        seen = names()
        if any(MESSAGE in t for t in seen):
            ok("message")
        if "accepted" in done and not {"Stop", "Accept"} & set(seen):
            ok("ended")
            say("windows after the end:", seen)
            break
        time.sleep(3)
    missing = {"accepted", "typed", "file", "message", "stopped", "ended"} - done
    assert not missing, f"missing: {missing}"


def helper(n):
    subprocess.Popen(["KayzenRemote.exe"])
    time.sleep(25)
    # The first look at the window only wakes up its accessible names.
    for _ in range(10):
        if click("000 000 000"):
            break
        time.sleep(1)
    else:
        raise SystemExit("number field not found")
    time.sleep(1)
    keys(n)
    time.sleep(1)
    shot("number")
    say("number typed:", [t for t in names() if "9 digits" in t])
    # A link of the website replaces what is in the field, without connecting.
    pyautogui.press("backspace", presses=9)
    time.sleep(1)
    os.startfile(f"kayzenremote://{n}")
    time.sleep(6)
    shot("link")
    pyautogui.hotkey("ctrl", "a"); pyautogui.hotkey("ctrl", "c")
    time.sleep(1)
    linked = re.sub(r"\D", "", pyperclip.paste())
    say("OK link" if linked == n else f"link NOT OK: {linked}")
    if linked != n:
        click("000 000 000"); keys(n)
    time.sleep(1)
    click("Connect")
    for _ in range(40):
        time.sleep(3); shot("helper")
        if "Full screen" in names():
            break
    say("connected:", names())
    time.sleep(8)

    def step(name, wait=6, **k):
        say(name, "clicked" if click(name, **k) else "NOT FOUND")
        time.sleep(wait); shot("helper-" + re.sub(r"\W", "-", name))

    pyautogui.click(300, 350)
    time.sleep(2)
    keys(TEXT)
    time.sleep(6); shot("helper-typed")

    step("Write a message")
    say(names())
    pyautogui.write(MESSAGE, interval=0.1)
    pyautogui.press("enter")
    time.sleep(6); shot("helper-message")

    (Path.home() / FILE).write_text(TEXT)
    step("Send a file", 40)
    say(names())
    pyautogui.moveTo(180, 600)
    for _ in range(10):
        pyautogui.scroll(-600)
    time.sleep(2)
    step(FILE)
    step("Send", 15)
    say(names())
    step("End")


{"helped": helped, "accept": accept, "helper": lambda: helper(sys.argv[2])}[sys.argv[1]]()
