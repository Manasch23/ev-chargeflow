"""Thin service wrappers around the validated MySQL workflow procedures."""

import db


def create_reservation(user_id, vehicle_id, charging_point_id, tariff_id, start_at, end_at):
    return db.call_procedure(
        "sp_create_reservation",
        [user_id, vehicle_id, charging_point_id, tariff_id, start_at, end_at],
    )


def cancel_reservation(reservation_id, reason):
    return db.call_procedure("sp_cancel_reservation", [reservation_id, reason])


def schedule_maintenance(charging_point_id, maintenance_type, starts_at, ends_at, notes):
    return db.call_procedure(
        "sp_schedule_maintenance",
        [charging_point_id, maintenance_type, starts_at, ends_at, notes],
    )


def start_session(reservation_id, initial_meter_kwh):
    return db.call_procedure("sp_start_charging_session", [reservation_id, initial_meter_kwh])


def record_energy_reading(session_id, recorded_at, meter_kwh):
    return db.call_procedure("sp_record_energy_reading", [session_id, recorded_at, meter_kwh])


def finalize_session(session_id):
    return db.call_procedure("sp_finalize_charging_session", [session_id])


def record_payment(session_id, amount, payment_method, payment_status, idempotency_key, provider_reference):
    return db.call_procedure(
        "sp_record_payment",
        [session_id, amount, payment_method, payment_status, idempotency_key, provider_reference],
    )
