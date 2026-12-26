import math

BASE_URL = "https://busam.onrender.com"
PRICE_PER_RIDE = 20

# Which company each route belongs to — a pass only works on that company's buses
ROUTE_COMPANY = {
    "mayuri_jamal": "Mayuri",
    "mayuri_baudha": "Mayuri",
    "sajha_koteshwor": "Sajha",
}


def haversine_km(lat1, lng1, lat2, lng2) -> float:
    """Straight-line distance between two GPS points, in kilometers."""
    R = 6371
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lng2 - lng1)

    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2) ** 2
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return R * c


def calculate_fare(distance_km: float) -> float:
    """Tiered fare based on distance. Used for wallet payment."""
    if distance_km <= 15:
        return 30.0
    elif distance_km <= 30:
        return 50.0
    elif distance_km <= 45:
        return 70.0
    else:
        return 90.0

STOP_COORDS = {
    "Kalanki": (27.6956, 85.2796),
    "Banasthali": (27.7249, 85.2978),
    "Balaju": (27.7310, 85.2981),
    "Sorhakhutte": (27.7160, 85.3070),
    "Lainchaur": (27.7194, 85.3151),
    "Jamal": (27.7093, 85.3152),
    "Samakhusi": (27.7273, 85.3175),
    "Chabahil": (27.7168, 85.3537),
    "Baudha": (27.7214, 85.3619),
    "Ratnapark": (27.7063, 85.3152),
    "Baneshwor": (27.6986, 85.3356),
    "Koteshwor": (27.6756, 85.3459),
}

ROUTE_STOPS = {
    "mayuri_jamal": ["Kalanki", "Banasthali", "Balaju", "Sorhakhutte", "Lainchaur", "Jamal"],
    "mayuri_baudha": ["Kalanki", "Banasthali", "Balaju", "Samakhusi", "Chabahil", "Baudha"],
    "sajha_koteshwor": ["Ratnapark", "Baneshwor", "Koteshwor"],
}

# Road distance in km between neighbouring stops.
# These are straight-line placeholders: replace them with your measurements.
SEGMENT_KM = {
    ("Kalanki", "Banasthali"): 3.7,
    ("Banasthali", "Balaju"): 0.7,
    ("Balaju", "Sorhakhutte"): 1.9,
    ("Sorhakhutte", "Lainchaur"): 0.9,
    ("Lainchaur", "Jamal"): 1.1,
    ("Balaju", "Samakhusi"): 2.0,
    ("Samakhusi", "Chabahil"): 3.8,
    ("Chabahil", "Baudha"): 0.9,
    ("Ratnapark", "Baneshwor"): 2.2,
    ("Baneshwor", "Koteshwor"): 2.8,
}


def nearest_stop_index(stops, lat, lng) -> int:
    return min(
        range(len(stops)),
        key=lambda i: haversine_km(lat, lng, *STOP_COORDS[stops[i]]),
    )


def route_distance_km(route_id, board_lat, board_lng, exit_lat, exit_lng) -> float:
    stops = ROUTE_STOPS.get(route_id)
    if not stops:
        return haversine_km(board_lat, board_lng, exit_lat, exit_lng)

    start = nearest_stop_index(stops, board_lat, board_lng)
    end = nearest_stop_index(stops, exit_lat, exit_lng)
    low, high = sorted((start, end))
    return sum(SEGMENT_KM[(stops[i], stops[i + 1])] for i in range(low, high))