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
