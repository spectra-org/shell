#!/usr/bin/env python3
# Writes a radicale filesystem store with two invented calendars and a week
# of invented events around 2026-12-04 (the demo's fixed date), times in UTC.
#   calendar_events.py <radicale collection root> <user>
import json
import os
import sys

root, user = sys.argv[1:3]
CALS = {
    "work": ("Work", "#8aadf4"),
    "personal": ("Personal", "#a6da95"),
}
# (calendar, day of December 2026 (0 = Nov 30), start "HH:MM" or None for all-day, minutes, title, location)
EVENTS = [
    ("work", 0, "09:00", 30, "Team stand-up", ""),
    ("work", 0, "14:00", 90, "Roadmap review", "Room Danube"),
    ("personal", 0, "18:30", 60, "Climbing", "Boulderbar"),
    ("work", 1, "09:00", 30, "Team stand-up", ""),
    ("work", 1, "11:00", 60, "Design crit: lock screen", "Studio"),
    ("personal", 1, "19:00", 120, "Dinner with Mira", "Café Lumen"),
    ("work", 2, "09:00", 30, "Team stand-up", ""),
    ("work", 2, "13:00", 180, "Focus: release notes", ""),
    ("personal", 2, "17:30", 45, "Dentist", "Praxis Weber"),
    ("work", 3, "09:00", 30, "Team stand-up", ""),
    ("work", 3, "10:30", 60, "1:1 with Jonas", ""),
    ("work", 3, "15:00", 60, "Interview: frontend", "Video call"),
    ("personal", 4, None, 1, "Mira's birthday", ""),
    ("work", 4, "09:00", 30, "Team stand-up", ""),
    ("work", 4, "11:00", 60, "Sprint demo", "Room Danube"),
    ("personal", 4, "12:30", 60, "Lunch with Mira", "The usual place"),
    ("work", 4, "15:30", 90, "Retro and planning", ""),
    ("personal", 4, "19:30", 150, "Concert: Low Tide Choir", "Arena Wien"),
    ("personal", 5, "10:00", 120, "Farmers market", "Karmelitermarkt"),
    ("personal", 5, "16:00", 90, "Call home", ""),
    ("personal", 6, "11:00", 180, "Hike: Kahlenberg", ""),
    ("personal", 6, "19:00", 60, "Meal prep", ""),
    ("work", 7, "09:00", 30, "Team stand-up", ""),
    ("work", 7, "10:00", 120, "Quarterly planning", "Room Danube"),
]


def stamp(day, hhmm, add=0):
    # Day 0 is 2026-11-30 (a Monday).
    from datetime import datetime, timedelta
    t = datetime(2026, 11, 30) + timedelta(days=day)
    if hhmm:
        h, m = map(int, hhmm.split(":"))
        t += timedelta(hours=h, minutes=m + add)
        return t.strftime("%Y%m%dT%H%M%SZ")
    return (t + timedelta(days=add)).strftime("%Y%m%d")


for cal, (name, colour) in CALS.items():
    d = os.path.join(root, "collection-root", user, cal)
    os.makedirs(d, exist_ok=True)
    json.dump({"tag": "VCALENDAR", "D:displayname": name, "ICAL:calendar-color": colour,
               "C:supported-calendar-component-set": "VEVENT"}, open(os.path.join(d, ".Radicale.props"), "w"))

for i, (cal, day, start, mins, title, where) in enumerate(EVENTS):
    uid = f"demo-{i:02d}@spectra.invalid"
    if start:
        when = f"DTSTART:{stamp(day, start)}\r\nDTEND:{stamp(day, start, mins)}\r\n"
    else:
        when = f"DTSTART;VALUE=DATE:{stamp(day, None)}\r\nDTEND;VALUE=DATE:{stamp(day, None, mins)}\r\n"
    loc = f"LOCATION:{where}\r\n" if where else ""
    ics = ("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Spectra demo//EN\r\nBEGIN:VEVENT\r\n"
           f"UID:{uid}\r\nDTSTAMP:20261120T090000Z\r\n{when}SUMMARY:{title}\r\n{loc}"
           "END:VEVENT\r\nEND:VCALENDAR\r\n")
    with open(os.path.join(root, "collection-root", user, cal, f"demo-{i:02d}.ics"), "w", newline="") as f:
        f.write(ics)
