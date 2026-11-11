"""API v1 routers."""
from fastapi import APIRouter

from . import addresses, admin, auth, cart, catalog, notifications, orders, riders, security_admin, users

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(users.router)
api_router.include_router(catalog.router)
api_router.include_router(cart.router)
api_router.include_router(orders.router)
api_router.include_router(riders.router)
api_router.include_router(notifications.router)
api_router.include_router(admin.router)
api_router.include_router(security_admin.router)
api_router.include_router(addresses.router)
