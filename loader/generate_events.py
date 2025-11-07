#!/usr/bin/env python3
"""Synthetic event generator for the realtime_event_data_warehouse demo."""
from __future__ import annotations

import argparse
import json
import os
import random
import sys
import time
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Iterable, List

from clickhouse_connect import get_client

PAGE_VIEWS = [
    '/home',
    '/pricing',
    '/product/widget',
    '/product/gadget',
    '/cart',
    '/checkout',
    '/docs',
    '/blog',
    '/blog/new-feature',
]

SOURCES = ['organic', 'paid_search', 'email', 'referral', 'social']
DEVICES = ['desktop', 'mobile', 'tablet']
CURRENCIES = ['USD', 'EUR', 'GBP']
PRODUCT_IDS = ['SKU-100', 'SKU-200', 'SKU-250', 'SKU-300', 'SKU-400']

BATCH_SIZE = 10_000
DEFAULT_DAYS = 10
DEFAULT_USERS = 500
DEFAULT_EVENTS_PER_USER = 10


@dataclass
class Event:
    event_time: datetime
    user_id: str
    session_id: str
    event_name: str
    source: str
    device: str
    props: dict

    def to_json_row(self) -> str:
        """Serialize the event to a JSONEachRow-compatible string."""
        payload = {
            'event_time': self.event_time.strftime('%Y-%m-%d %H:%M:%S.%f')[:-3],
            'user_id': self.user_id,
            'session_id': self.session_id,
            'event_name': self.event_name,
            'source': self.source,
            'device': self.device,
            'props': json.dumps(self.props, separators=(',', ':')),
        }
        return json.dumps(payload, separators=(',', ':'))


def parse_args(argv: List[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Generate synthetic ClickHouse events.')
    parser.add_argument('--days', type=int, default=DEFAULT_DAYS, help='Number of days of history to generate.')
    parser.add_argument('--users', type=int, default=DEFAULT_USERS, help='Number of unique users to generate.')
    parser.add_argument('--events-per-user', type=int, default=DEFAULT_EVENTS_PER_USER,
                        help='Average events per user per day.')
    parser.add_argument('--seed', type=int, default=42, help='Random seed for deterministic output.')
    return parser.parse_args(argv)


def get_clickhouse_client():
    host = os.getenv('CH_HOST', 'localhost')
    port = int(os.getenv('CH_HTTP_PORT', '8123'))
    username = os.getenv('CH_USER', 'default')
    password = os.getenv('CH_PASSWORD', '')
    database = os.getenv('CH_DB', 'raw')

    return get_client(host=host, port=port, username=username, password=password, database=database, interface='http')


def choose_source(rng: random.Random) -> str:
    weight = rng.random()
    if weight < 0.55:
        return 'organic'
    if weight < 0.7:
        return 'paid_search'
    if weight < 0.85:
        return 'email'
    if weight < 0.95:
        return 'referral'
    return 'social'


def choose_device(rng: random.Random) -> str:
    return rng.choices(DEVICES, weights=[0.6, 0.35, 0.05], k=1)[0]


def build_event_stream(rng: random.Random, user_id: str, start_date: datetime, days: int,
                       events_per_user: int) -> Iterable[Event]:
    signup_day = None
    if rng.random() < 0.8:
        signup_day = rng.randint(0, days - 1)

    purchase_day = None
    if signup_day is not None and rng.random() < 0.45:
        purchase_day = signup_day + rng.randint(0, max(days - signup_day - 1, 0))
        purchase_day = min(purchase_day, days - 1)

    for day_offset in range(days):
        event_date = start_date + timedelta(days=day_offset)
        day_start = datetime.combine(event_date.date(), datetime.min.time())
        session_id = f"{user_id}-{event_date.strftime('%Y%m%d')}-{rng.getrandbits(24):06x}"
        source = choose_source(rng)
        device = choose_device(rng)

        expected = max(events_per_user, 1)
        spread = max(expected // 2, 1)
        todays_events = max(0, int(rng.normalvariate(expected, spread)))

        timestamps = sorted(
            day_start + timedelta(seconds=rng.uniform(0, 86399))
            for _ in range(todays_events)
        )

        for event_time in timestamps:
            page = rng.choice(PAGE_VIEWS)
            props = {
                'page': page,
                'product_id': '',
                'price': 0.0,
                'currency': rng.choice(CURRENCIES),
            }

            # Default event is a page view
            event_name = 'page_view'

            if signup_day is not None and day_offset >= signup_day and rng.random() < 0.1:
                event_name = 'signup_completed'

            if purchase_day is not None and day_offset >= purchase_day and rng.random() < 0.2:
                event_name = 'purchase_completed'
                product = rng.choice(PRODUCT_IDS)
                props['product_id'] = product
                props['price'] = round(rng.uniform(20, 250), 2)
                props['currency'] = rng.choice(CURRENCIES)

            # Occasionally emit other noise events
            if rng.random() < 0.05 and event_name == 'page_view':
                event_name = rng.choice(['feature_used', 'cta_clicked'])

            yield Event(
                event_time=event_time,
                user_id=user_id,
                session_id=session_id,
                event_name=event_name,
                source=source,
                device=device,
                props=props,
            )

        # Guarantee signups and purchases occur if scheduled but random draw missed
        if signup_day is not None and day_offset == signup_day:
            signup_time = day_start + timedelta(seconds=rng.uniform(0, 86399))
            yield Event(
                event_time=signup_time,
                user_id=user_id,
                session_id=session_id,
                event_name='signup_completed',
                source=source,
                device=device,
                props={'page': '/signup', 'product_id': '', 'price': 0.0, 'currency': rng.choice(CURRENCIES)},
            )
        if purchase_day is not None and day_offset == purchase_day:
            purchase_time = day_start + timedelta(seconds=rng.uniform(0, 86399))
            product = rng.choice(PRODUCT_IDS)
            yield Event(
                event_time=purchase_time,
                user_id=user_id,
                session_id=session_id,
                event_name='purchase_completed',
                source=source,
                device=device,
                props={
                    'page': '/checkout',
                    'product_id': product,
                    'price': round(rng.uniform(20, 250), 2),
                    'currency': rng.choice(CURRENCIES),
                },
            )


def flush_buffer(client, buffer: List[str], target_table: str) -> int:
    if not buffer:
        return 0
    payload = '\n'.join(buffer) + '\n'
    client.command(f'INSERT INTO {target_table} FORMAT JSONEachRow', data=payload.encode('utf-8'))
    inserted = len(buffer)
    buffer.clear()
    return inserted


def main(argv: List[str]) -> int:
    args = parse_args(argv)
    rng = random.Random(args.seed)
    start_date = datetime.utcnow() - timedelta(days=args.days - 1)

    database = os.getenv('CH_DB', 'raw')
    target_table = f'{database}.events'

    client = get_clickhouse_client()

    buffer: List[str] = []
    total_inserted = 0
    t0 = time.time()

    for user_idx in range(args.users):
        user_id = f'user_{user_idx:05d}'
        events = sorted(
            build_event_stream(rng, user_id, start_date, args.days, args.events_per_user),
            key=lambda e: e.event_time,
        )
        for event in events:
            buffer.append(event.to_json_row())
            if len(buffer) >= BATCH_SIZE:
                total_inserted += flush_buffer(client, buffer, target_table)

    total_inserted += flush_buffer(client, buffer, target_table)
    elapsed = time.time() - t0
    print(f'Inserted {total_inserted} events in {elapsed:.2f}s')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
