#!/usr/bin/env python3
"""Run Flutter widgets against real Django HTTP and a disposable local PostgreSQL.

Never deploys code or connects to a remote database; DB settings are overridden.
Requirements: installed Django/backend dependencies, Flutter, PostgreSQL tools.
"""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]


def port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


def seed():
    from django.contrib.auth.models import User
    from accounts.models import UserProfile
    from crops.models import Crop
    from inquiries.models import Inquiry, Order, Review

    password = secrets.token_urlsafe(28)
    User.objects.create_user(username='e2e-no-profile')

    def user(name, role, **kwargs):
        value = User.objects.create_user(username=name, email=f'{name}@example.invalid', password=password, **kwargs)
        UserProfile.objects.create(user=value, role=role, is_email_verified=True, address='Multan')
        return value

    buyer = user('e2e-buyer', 'buyer', first_name='E2E Buyer')
    farmer = user('e2e-farmer', 'farmer', first_name='E2E Ayesha', last_name='Khan',
                  date_joined=datetime(2020, 1, 2, tzinfo=timezone.utc))
    empty = user('e2e-empty', 'farmer', first_name='E2E Empty Farmer')
    UserProfile.objects.filter(user=empty).update(address='House 42, Private Street, Multan')
    suspended = user('e2e-suspended', 'farmer', is_active=False)

    def crop(name, **kwargs):
        return Crop.objects.create(farmer=farmer, name=name, category='grains',
            quantity=kwargs.pop('quantity', 10), price_per_unit=25,
            farm_location='Multan', unit='kg', **kwargs)

    crops = [crop(f'E2E Listing {n:02d}') for n in range(1, 23)]
    crop('E2E Draft must stay private', status='draft')
    crop('E2E Sold out must stay excluded', status='sold_out', quantity=0)

    def order(status='completed'):
        inquiry = Inquiry.objects.create(crop=crops[0], farmer=farmer, buyer=buyer,
            offered_price=25, quantity_requested=1, message='Isolated E2E', status='completed')
        return Order.objects.create(inquiry=inquiry, crop=crops[0], farmer=farmer, buyer=buyer,
            quantity=1, price_per_unit=25, total_price=25, status=status)

    for n in range(1, 22):
        Review.objects.create(order=order(), buyer=buyer, farmer=farmer,
            rating=3 if n == 1 else 5, comment=f'E2E visible review {n:02d}',
            farmer_reply='E2E farmer reply')
    Review.objects.create(order=order(), buyer=buyer, farmer=farmer, rating=1,
                          comment='E2E hidden review must stay private', is_hidden=True)
    order()  # 23 completed orders, including one without a review.
    order('cancelled')
    return {
        'email': buyer.email, 'password': password, 'buyer_id': buyer.pk,
        'farmer_id': farmer.pk, 'farmer_profile_id': farmer.profile.pk,
        'empty_farmer_id': empty.pk, 'suspended_farmer_id': suspended.pk,
        'first_crop_id': crops[-1].pk, 'last_crop_id': crops[0].pk,
        'visible_reviews': 21, 'active_crops': 22, 'completed_orders': 23,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend', type=Path, required=True)
    parser.add_argument('--pg-bin', type=Path, default=Path('/opt/homebrew/opt/postgresql@17/bin'))
    args = parser.parse_args()
    backend = args.backend.resolve()
    if not (backend / 'accounts/public_farmer.py').is_file():
        parser.error('Backend public farmer implementation is missing')
    work = Path(tempfile.mkdtemp(prefix='agri-farmer-e2e-', dir='/private/tmp'))
    # Short UNIX-socket directory for PostgreSQL's socket path limit.
    db = work / 'db'
    pg_port, http_port = port(), port()
    marker = secrets.token_hex(24)
    env = os.environ.copy()
    env.update({
        'PYTHONDONTWRITEBYTECODE': '1', 'PYTHONPATH': f'{work}:{backend}',
        'DJANGO_SETTINGS_MODULE': 'isolated_farmer_settings',
        'DATABASE_URL': '', 'DB_HOST': str(work), 'DB_PORT': str(pg_port),
        'DB_NAME': 'farmer_profile_e2e', 'DB_USER': 'isolated', 'DB_PASSWORD': '',
        'SECRET_KEY': secrets.token_urlsafe(48), 'DEBUG': 'False',
        'PRIMARY_ADMIN_EMAIL': 'primary@example.invalid',
        'CLOUDINARY_CLOUD_NAME': 'isolated', 'CLOUDINARY_API_KEY': 'isolated',
        'CLOUDINARY_API_SECRET': 'isolated', 'BREVO_API_KEY': '', 'GEMINI_API_KEY': '',
        'OPENWEATHER_API_KEY': '', 'GOOGLE_CLIENT_ID': 'isolated',
        'ENABLE_MARKET_INTELLIGENCE': 'False',
    })
    (work / 'isolated_farmer_settings.py').write_text(f'''
from core.settings import *
assert DATABASES['default']['HOST'] == {str(work)!r}
assert DATABASES['default']['NAME'] == 'farmer_profile_e2e'
assert not DATABASE_URL
ALLOWED_HOSTS = ['127.0.0.1', 'localhost', 'testserver']
ROOT_URLCONF = 'isolated_farmer_urls'
EMAIL_BACKEND = 'django.core.mail.backends.locmem.EmailBackend'
PASSWORD_HASHERS = ['django.contrib.auth.hashers.MD5PasswordHasher']
STORAGES = {{
    'default': {{'BACKEND': 'django.core.files.storage.InMemoryStorage'}},
    'staticfiles': {{'BACKEND': 'django.contrib.staticfiles.storage.StaticFilesStorage'}},
}}
''')
    (work / 'isolated_farmer_urls.py').write_text(f'''
from django.http import JsonResponse
from django.urls import path
from core.urls import urlpatterns as real_patterns

def isolated_marker(request):
    return JsonResponse({{'isolated_marker': {marker!r}}})

urlpatterns = [path('__isolated__/', isolated_marker)] + real_patterns
''')
    server = None
    started = False
    pgctl = str(args.pg_bin / 'pg_ctl')
    try:
        subprocess.run([str(args.pg_bin / 'initdb'), '-D', str(db), '--no-locale', '-E', 'UTF8',
                        '-U', 'isolated', '--auth-local=trust', '--auth-host=reject'],
                       check=True, stdout=subprocess.DEVNULL)
        subprocess.run([pgctl, '-D', str(db), '-l', str(work / 'postgres.log'),
                        '-o', f'-k {work} -h "" -p {pg_port}', '-w', 'start'], check=True)
        started = True
        subprocess.run([str(args.pg_bin / 'createdb'), '-h', str(work), '-p', str(pg_port),
                        '-U', 'isolated', 'farmer_profile_e2e'], check=True)
        os.environ.update(env)
        sys.dont_write_bytecode = True
        sys.path[:0] = [str(work), str(backend)]
        import django
        django.setup()
        from django.core.management import call_command
        call_command('check')
        call_command('makemigrations', check=True, dry_run=True)
        call_command('test', 'accounts.test_public_farmer', 'crops.test_marketplace',
                     'inquiries.test_reviews', interactive=False, verbosity=1)
        call_command('migrate', interactive=False, verbosity=0)
        manifest = seed()
        from crops.models import Crop
        from inquiries.models import Inquiry, Order, Review
        domain_models = (Crop, Inquiry, Order, Review)
        before = {model.__name__: list(model.objects.order_by('pk').values()) for model in domain_models}
        manifest['test_font'] = str(Path(shutil.which('flutter')).resolve().parents[1] / 'packages/flutter_tools/static/Ahem.ttf')
        manifest.update(base_url=f'http://127.0.0.1:{http_port}', isolated_marker=marker)
        config = work / 'fixture.json'
        config.write_text(json.dumps(manifest))
        config.chmod(0o600)
        with (work / 'django.log').open('w') as log:
            server = subprocess.Popen([sys.executable, 'manage.py', 'runserver',
                f'127.0.0.1:{http_port}', '--noreload'], cwd=backend, env=env, stdout=log, stderr=log)
        for _ in range(100):
            if server.poll() is not None:
                raise RuntimeError('Isolated Django server exited before startup')
            try:
                with urlopen(manifest['base_url'] + '/__isolated__/', timeout=1) as response:
                    if json.load(response)['isolated_marker'] == marker:
                        break
            except (OSError, ValueError):
                time.sleep(0.1)
        else:
            raise RuntimeError('Isolated server did not become ready')
        print('Isolated Django HTTP ready; running real Flutter-to-Django flow.', flush=True)
        subprocess.run(['flutter', 'test', '--no-pub', 'test/e2e/farmer_public_profile_live_test.dart',
            f'--dart-define=FARMER_E2E_FIXTURE={config}', '--reporter', 'expanded'],
            cwd=ROOT, env=env, check=True, timeout=240)
        after = {model.__name__: list(model.objects.order_by('pk').values()) for model in domain_models}
        if after != before:
            raise RuntimeError('Read-only flow unexpectedly modified crop/order/inquiry/review data')
        print('Verified crop, inquiry, order and review rows unchanged after the flow.', flush=True)
        print('E2E verification passed. No production API or database was used.', flush=True)
    finally:
        if server is not None:
            server.terminate()
            try:
                server.wait(timeout=10)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait()
        try:
            from django.db import connections
            connections.close_all()
        except ImportError:
            pass
        if started:
            subprocess.run([pgctl, '-D', str(db), '-m', 'fast', '-w', 'stop'], check=True)
        shutil.rmtree(work)
        print('Removed isolated fixture files and PostgreSQL cluster.', flush=True)


if __name__ == '__main__':
    main()
