import json
import time
from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from utils import haversine_km
from driver_routes import driver_can_broadcast

router = APIRouter()

connected_passengers: list[WebSocket] = []

# Per-route live bus state, so multiple buses can broadcast at once
# without overwriting each other's location/speed.
# route_id -> {
#   "lat", "lng", "driver_online", "speed_kmh",
#   "_prev_lat", "_prev_lng", "_prev_time", "_speed_samples"
# }
bus_states: dict[str, dict] = {}

MAX_SPEED_SAMPLES = 20  # ~20 samples at 3-sec intervals ≈ 60 sec rolling window
MIN_MOVEMENT_SPEED_KMH = 0.5  # readings below this are treated as "stopped"


def _new_bus_state() -> dict:
    return {
        "lat": None,
        "lng": None,
        "driver_online": True,
        "speed_kmh": 0.0,
        "_prev_lat": None,
        "_prev_lng": None,
        "_prev_time": None,
        "_speed_samples": [],
    }


def _public_state(bus_id: str, state: dict) -> dict:
    return {
        "bus_id": bus_id,
        "route_id": state["route_id"],
        "lat": state["lat"],
        "lng": state["lng"],
        "driver_online": state["driver_online"],
        "speed_kmh": round(state["speed_kmh"], 1),
    }

async def _broadcast(payload: dict):
    text = json.dumps(payload)
    for passenger in connected_passengers:
        await passenger.send_text(text)


@router.websocket("/ws/driver")
async def driver_socket(websocket: WebSocket):
    """
    The driver's phone connects here ONCE, then keeps sending
    new locations (+ route_id) over this same open connection.
    The route_id is tracked locally per-connection so a disconnect
    only clears THIS bus's state, not every bus on the system.
    """
    await websocket.accept()
    active_route_id: str | None = None
    bus_id = None
    checked_route = None
    print("Driver connected")

    try:
        while True:
            data = await websocket.receive_text()
            location = json.loads(data)  # {"lat": ..., "lng": ..., "route_id": ...}

            route_id = location.get("route_id")
            if route_id is None:
                continue  # ignore malformed messages with no route
            if route_id != checked_route:
                bus_id = driver_can_broadcast(location.get("token"), route_id)
                if bus_id is None:
                    await websocket.close(code=1008)
                    return
                checked_route = route_id

            active_route_id = route_id
            state = bus_states.setdefault(bus_id, _new_bus_state())
            state["route_id"] = route_id
            state["driver_online"] = True

            new_lat = location.get("lat")
            new_lng = location.get("lng")
            now = time.time()

            # ---- Speed calculation (smoothed rolling average), per bus ----
            if (
                state["_prev_lat"] is not None
                and state["_prev_time"] is not None
                and new_lat is not None
            ):
                time_elapsed = now - state["_prev_time"]
                if time_elapsed > 0.5:  # avoid divide-by-zero / noise on fast repeats
                    dist = haversine_km(
                        state["_prev_lat"], state["_prev_lng"], new_lat, new_lng
                    )
                    instantaneous_speed = (dist / time_elapsed) * 3600  # km/h

                    if instantaneous_speed >= MIN_MOVEMENT_SPEED_KMH:
                        state["_speed_samples"].append(instantaneous_speed)
                        if len(state["_speed_samples"]) > MAX_SPEED_SAMPLES:
                            state["_speed_samples"].pop(0)

                    state["speed_kmh"] = (
                        sum(state["_speed_samples"]) / len(state["_speed_samples"])
                        if state["_speed_samples"] else 0.0
                    )

            state["_prev_lat"] = new_lat
            state["_prev_lng"] = new_lng
            state["_prev_time"] = now
            state["lat"] = new_lat
            state["lng"] = new_lng

            print(f"[{route_id}] location: {new_lat},{new_lng} speed={state['speed_kmh']:.1f} km/h")

            await _broadcast(_public_state(bus_id, state))
    
    except WebSocketDisconnect:
        print(f"Driver disconnected (route {active_route_id})")
        if bus_id is not None and bus_id in bus_states:
            state = bus_states[bus_id]
            state["driver_online"] = False
            state["lat"] = None
            state["lng"] = None
            state["speed_kmh"] = 0.0
            state["_prev_lat"] = None
            state["_prev_lng"] = None
            state["_prev_time"] = None
            state["_speed_samples"].clear()

            await _broadcast(_public_state(bus_id, state))


@router.websocket("/ws/passenger")
async def passenger_socket(websocket: WebSocket):
    """
    The passenger's phone connects here ONCE, then just listens.
    On connect it gets a snapshot of every bus currently known,
    so a late-joining passenger sees the full picture immediately
    instead of just whichever bus happens to send next.
    """
    await websocket.accept()
    connected_passengers.append(websocket)
    print("Passenger connected")

    snapshot = {
        "type": "snapshot",
        "buses": [
            _public_state(bus_id, state)
            for bus_id, state in bus_states.items()
        ],
    }
    await websocket.send_text(json.dumps(snapshot))

    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        connected_passengers.remove(websocket)
        print("Passenger disconnected")