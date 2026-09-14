import json
import time
from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from utils import haversine_km

router = APIRouter()

# Every passenger currently connected and listening for updates
connected_passengers: list[WebSocket] = []

# The most recent location + route the driver sent — so a passenger
# who connects late still sees where the bus currently is
latest_location = {"lat": None, "lng": None, "route_id": None}

# Whether a driver is currently connected/broadcasting
driver_online = False

# ---- Speed tracking state ----
previous_location = {"lat": None, "lng": None, "time": None}
current_speed_kmh = 0.0
speed_samples = []  # recent speed readings, for smoothing
MAX_SPEED_SAMPLES = 20  # ~20 samples at 3-sec intervals ≈ 60 sec rolling window
MIN_MOVEMENT_SPEED_KMH = 0.5  # readings below this are treated as "stopped", not counted in the average


@router.websocket("/ws/driver")
async def driver_socket(websocket: WebSocket):
    """
    The driver's phone connects here ONCE, then keeps sending
    new locations (+ route_id) over this same open connection.
    """
    global driver_online, current_speed_kmh
    await websocket.accept()
    driver_online = True
    print("Driver connected")

    try:
        while True:
            data = await websocket.receive_text()
            location = json.loads(data)  # {"lat": ..., "lng": ..., "route_id": ...}

            new_lat = location.get("lat")
            new_lng = location.get("lng")
            now = time.time()

            # ---- Speed calculation (smoothed rolling average) ----
            if (
                previous_location["lat"] is not None
                and previous_location["time"] is not None
                and new_lat is not None
            ):
                time_elapsed = now - previous_location["time"]
                if time_elapsed > 0.5:  # avoid divide-by-zero / noise on very fast repeats
                    dist = haversine_km(
                        previous_location["lat"], previous_location["lng"], new_lat, new_lng
                    )
                    instantaneous_speed = (dist / time_elapsed) * 3600  # km/h

                    # only count genuine movement in the rolling average —
                    # this stops brief red-light/stop-sign pauses from dragging
                    # the average toward 0 every single time
                    if instantaneous_speed >= MIN_MOVEMENT_SPEED_KMH:
                        speed_samples.append(instantaneous_speed)
                        if len(speed_samples) > MAX_SPEED_SAMPLES:
                            speed_samples.pop(0)

                    current_speed_kmh = (
                        sum(speed_samples) / len(speed_samples) if speed_samples else 0.0
                    )

            previous_location["lat"] = new_lat
            previous_location["lng"] = new_lng
            previous_location["time"] = now

            latest_location["lat"] = new_lat
            latest_location["lng"] = new_lng
            latest_location["route_id"] = location.get("route_id")
            print(f"Received location: {latest_location}, speed: {current_speed_kmh:.1f} km/h")

            # Push this new location to every connected passenger
            payload = json.dumps({
                **latest_location,
                "driver_online": True,
                "speed_kmh": round(current_speed_kmh, 1),
            })
            for passenger in connected_passengers:
                await passenger.send_text(payload)

    except WebSocketDisconnect:
        driver_online = False
        latest_location["lat"] = None
        latest_location["lng"] = None
        latest_location["route_id"] = None
        previous_location["lat"] = None
        previous_location["lng"] = None
        previous_location["time"] = None
        speed_samples.clear()
        current_speed_kmh = 0.0
        print("Driver disconnected")

        # Let passengers know the bus went offline
        payload = json.dumps({
            "lat": None, "lng": None, "route_id": None,
            "driver_online": False, "speed_kmh": 0.0,
        })
        for passenger in connected_passengers:
            await passenger.send_text(payload)


@router.websocket("/ws/passenger")
async def passenger_socket(websocket: WebSocket):
    """
    The passenger's phone connects here ONCE, then just listens.
    """
    await websocket.accept()
    connected_passengers.append(websocket)
    print("Passenger connected")

    # Send whatever the last known state was immediately, so a
    # late-joining passenger isn't left staring at a blank map
    await websocket.send_text(json.dumps({
        **latest_location,
        "driver_online": driver_online,
        "speed_kmh": round(current_speed_kmh, 1),
    }))

    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        connected_passengers.remove(websocket)
        print("Passenger disconnected")