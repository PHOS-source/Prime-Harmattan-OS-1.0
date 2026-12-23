# Event Management System

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
</cite>

## Table of Contents
1. [Introduction](#introduction)
2. [Project Structure](#project-structure)
3. [Core Components](#core-components)
4. [Architecture Overview](#architecture-overview)
5. [Detailed Component Analysis](#detailed-component-analysis)
6. [Dependency Analysis](#dependency-analysis)
7. [Performance Considerations](#performance-considerations)
8. [Troubleshooting Guide](#troubleshooting-guide)
9. [Conclusion](#conclusion)

## Introduction
This document explains the primed daemon’s event management system. It focuses on the circular event buffer that stores up to 32 system notifications and status updates, the prime_event structure with timestamp and text fields, the push_event() function for adding events, and the events_json() function for retrieving events in chronological order. It also documents the indexing mechanism using event_next and event_count, how events are generated from various system operations (firewall mode changes, web fetches, application activities), and the retrieval protocol via the 'events' command including the JSON response format with timestamps and escaped text content.

## Project Structure
The event management logic is implemented within the primed daemon:
- Circular buffer and event structures are defined in the daemon source file.
- Timestamps and JSON escaping utilities come from the common library header and implementation.

```mermaid
graph TB
subgraph "Daemon"
P["primed.c<br/>Event buffer, push_event(), events_json()"]
end
subgraph "Common Library"
C_H["common.h<br/>API declarations"]
C_C["common.c<br/>prime_now_ms(), prime_json_escape()"]
end
P --> C_H
P --> C_C
```

**Diagram sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [common.h:47-51](file://system/include/prime/common.h#L47-L51)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

**Section sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [common.h:47-51](file://system/include/prime/common.h#L47-L51)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

## Core Components
- Circular event buffer: A fixed-size array of prime_event with capacity EVENT_MAX=32.
- prime_event structure: Contains a monotonic millisecond timestamp at_ms and a text field with maximum length EVENT_TEXT.
- Indexing variables:
  - event_next: points to the next slot to write.
  - event_count: number of valid entries currently in the buffer (capped at EVENT_MAX).
- Functions:
  - push_event(): writes a new event into the buffer, advances indices, and caps count.
  - events_json(): serializes all stored events in chronological order as a JSON array.

Key definitions and data structures:
- Buffer size constant: EVENT_MAX = 32
- Text field size: EVENT_TEXT = 200
- prime_event fields: at_ms (long long), text[EVENT_TEXT]

Indexing behavior:
- On push, the current slot is written, then event_next wraps around modulo EVENT_MAX.
- event_count increases until it reaches EVENT_MAX; after that, overwrites occur without changing count.
- Retrieval computes the oldest index as (event_next + EVENT_MAX - event_count) % EVENT_MAX and iterates forward by i from 0 to event_count-1.

**Section sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

## Architecture Overview
The event system integrates into the primed daemon’s request handling pipeline:
- Events are pushed from multiple system operations (e.g., firewall mode changes, startup, notify command).
- Clients retrieve events via the 'events' IPC command, which triggers events_json() serialization.
- Timestamps use monotonic milliseconds; text is JSON-escaped before inclusion.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed.c handle_request()"
participant Events as "events_json()"
participant Common as "common.c prime_json_escape()/prime_now_ms()"
Client->>Primed : "events"
Primed->>Events : build JSON array
loop For each event (i < event_count)
Events->>Common : prime_json_escape(text)
Common-->>Events : escaped text
Events->>Events : compute index from event_next/event_count
Events->>Events : append {"at_ms" : ..., "text" : ...}
end
Events-->>Primed : serialized JSON
Primed-->>Client : JSON line with "ok" : true,"events" : [...]
```

**Diagram sources**
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

## Detailed Component Analysis

### Circular Buffer and prime_event Structure
- The buffer is an array of prime_event with capacity EVENT_MAX=32.
- Each entry has:
  - at_ms: monotonic timestamp in milliseconds obtained from prime_now_ms().
  - text: character array sized EVENT_TEXT=200.

Complexity:
- Insertion (push_event): O(1) time, O(1) space.
- Retrieval (events_json): O(event_count) time, O(1) extra space per iteration.

Indexing mechanics:
- Write pointer: event_next
- Count of valid entries: event_count (bounded by EVENT_MAX)
- Oldest index computation: (event_next + EVENT_MAX - event_count) % EVENT_MAX

```mermaid
flowchart TD
Start(["push_event(text)"]) --> GetSlot["slot = &events[event_next]"]
GetSlot --> SetTime["slot.at_ms = prime_now_ms()"]
SetTime --> CopyText["snprintf(slot.text, sizeof slot.text, \"%s\", text)"]
CopyText --> Advance["event_next = (event_next + 1) % EVENT_MAX"]
Advance --> CheckCount{"event_count < EVENT_MAX?"}
CheckCount --> |Yes| IncCount["event_count++"]
CheckCount --> |No| End(["Return"])
IncCount --> End
```

**Diagram sources**
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [common.c:293-300](file://system/lib/common.c#L293-L300)

**Section sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)

### Push Event Functionality
- push_event() records the current monotonic timestamp and copies the provided text into the next slot.
- It advances event_next with wrap-around and increments event_count until it reaches EVENT_MAX.

Usage examples in the daemon:
- Startup: pushes "primed started".
- Firewall mode change: pushes "firewall mode changed".
- Notify command: pushes user-provided message.

**Section sources**
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:649-650](file://system/daemons/primed.c#L649-L650)
- [primed.c:404-407](file://system/daemons/primed.c#L404-L407)
- [primed.c:383-390](file://system/daemons/primed.c#L383-L390)

### Event Retrieval Protocol: 'events' Command
- The 'events' command is handled by handle_request(), which calls events_json() and sends the resulting JSON line back to the client.
- events_json() builds a JSON object with "ok": true and an "events" array containing objects with "at_ms" and "text".
- Text is JSON-escaped using prime_json_escape() to ensure safe transmission.

JSON response shape:
- Top-level object: { "ok": true, "events": [...] }
- Each element: { "at_ms": <number>, "text": "<escaped string>" }
- Order: chronologically oldest first, based on event_count and event_next.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Handler as "handle_request()"
participant Builder as "events_json()"
participant Escape as "prime_json_escape()"
Client->>Handler : "events"
Handler->>Builder : build JSON
loop i from 0 to event_count-1
Builder->>Escape : escape(events[index].text)
Escape-->>Builder : escaped text
Builder->>Builder : append {"at_ms" : ...,"text" : ...}
end
Builder-->>Handler : JSON string
Handler-->>Client : send_reply(JSON)
```

**Diagram sources**
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-291](file://system/lib/common.c#L246-L291)

**Section sources**
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-291](file://system/lib/common.c#L246-L291)

### Event Generation Sources
Events are generated from several system operations:
- Daemon startup: pushes "primed started".
- Firewall mode changes: pushes "firewall mode changed" after successfully setting the mode.
- Explicit notifications: the 'notify' command accepts a message and pushes it into the buffer.

These events are later retrievable via the 'events' command and appear in chronological order in the JSON response.

**Section sources**
- [primed.c:649-650](file://system/daemons/primed.c#L649-L650)
- [primed.c:404-407](file://system/daemons/primed.c#L404-L407)
- [primed.c:383-390](file://system/daemons/primed.c#L383-L390)

## Dependency Analysis
The event system depends on:
- Monotonic timestamp utility: prime_now_ms()
- JSON escaping utility: prime_json_escape()
- Logging utility: prime_info() (used when pushing events)

```mermaid
graph LR
Push["push_event()"] --> Now["prime_now_ms()"]
Push --> Info["prime_info()"]
Retrieve["events_json()"] --> Escape["prime_json_escape()"]
Push --> Buffer["events[] / event_next / event_count"]
Retrieve --> Buffer
```

**Diagram sources**
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

**Section sources**
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

## Performance Considerations
- Fixed-size buffer (32 slots) ensures bounded memory usage and predictable performance.
- Insertion is O(1); retrieval is O(N) where N ≤ 32, making it efficient for small histories.
- JSON escaping is linear in text length; text is limited to EVENT_TEXT=200 bytes, keeping overhead minimal.
- Using monotonic clock avoids issues with wall-clock adjustments.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If events do not appear:
  - Verify the 'events' command is sent to the primed daemon socket.
  - Ensure events were pushed (e.g., firewall mode changed or notify was called).
- If timestamps seem incorrect:
  - Confirm monotonic clock availability; prime_now_ms() returns 0 on failure.
- If text appears malformed:
  - Ensure text is properly escaped; events_json() uses prime_json_escape() before inclusion.

**Section sources**
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [common.c:246-300](file://system/lib/common.c#L246-L300)

## Conclusion
The primed daemon’s event management system provides a compact, efficient circular buffer for storing up to 32 system notifications and status updates. With clear indexing via event_next and event_count, push_event() reliably inserts events with monotonic timestamps, while events_json() retrieves them in chronological order with safe JSON escaping. The 'events' command exposes these entries to clients in a simple JSON format, enabling UI components and tools to display recent system activity such as firewall mode changes and explicit notifications.