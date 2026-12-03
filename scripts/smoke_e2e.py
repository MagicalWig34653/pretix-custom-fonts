# Läuft in "pretix shell" im Container (siehe smoke.sh). Eine Zeile je Anweisungsblock,
# weil die Shell stdin interaktiv liest.
exec("""
from django.apps import apps
from django.core.files.base import ContentFile
from django.test import Client
from django_scopes import scopes_disabled
from pretix.base.models import Organizer, Team, User
from pretix.base.plugins import get_all_plugins
from pretix.plugins.ticketoutputpdf.signals import register_fonts

expected = ['pretix_custom_fonts', 'pretix_event_css_js', 'pretix_fontpackfree', 'pretix_mandatory_product', 'pretix_passbook', 'pretix_zugferd']
loaded = {p.module for p in get_all_plugins()}
for m in expected:
    state = apps.is_installed(m) and m in loaded
    print('PLUGIN', m, 'geladen' if state else 'FEHLT')
    assert state, m

with scopes_disabled():
    organizer = Organizer.objects.create(name='Smoke', slug='smoke')
    user = User.objects.create_user('smoke@localhost', 'smoke-Passwort-1234')
    team = Team.objects.create(organizer=organizer, name='Smoke', all_organizer_permissions=True, all_event_permissions=True, all_events=True)
    team.members.add(user)
    client = Client(HTTP_HOST='localhost')
    client.force_login(user)
    session = client.session
    import time
    session['pretix_auth_login_time'] = session['pretix_auth_last_used'] = int(time.time())
    session.save()
    base = '/control/organizer/smoke/fonts/'
    r = client.get(base)
    print('E2E Liste', r.status_code)
    assert r.status_code == 200, r.status_code
    from django.urls import reverse
    add = reverse('plugins:pretix_custom_fonts:add', kwargs={'organizer': 'smoke'})
    upload = ContentFile(bytes([0, 1, 0, 0]) + bytes(60), name='smoke.ttf')
    r = client.post(add, {'name': 'SmokeFont', 'style': 'regular', 'font_file': upload})
    print('E2E Upload', r.status_code)
    assert r.status_code == 302, r.status_code
    fonts = {}
    for receiver, response in register_fonts.send(0):
        fonts.update(response)
    assert 'SmokeFont' in fonts and fonts['SmokeFont']['regular']['truetype'], sorted(fonts)
    print('E2E register_fonts', fonts['SmokeFont']['regular']['truetype'])
print('E2E OK')
""")
