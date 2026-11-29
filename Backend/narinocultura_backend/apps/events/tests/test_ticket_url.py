"""Enlace opcional para comprar entradas: se envía al crear o editar y se devuelve en el evento."""
from apps.events.models import Event
from apps.events.tests.test_events import URL, EventTestCase

TICKETS = "https://entradas.example.com/noche-andina?ref=narino"


class EventTicketUrlTests(EventTestCase):
    def test_defaults_to_empty_and_is_returned(self):
        r = self.client.get(f"{URL}{self.published.id}/")
        self.assertEqual(r.data["ticket_url"], "")

    def test_is_sent_on_create_and_returned(self):
        r = self.as_user(self.artist).post(URL, self.payload(ticket_url=TICKETS), format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["ticket_url"], TICKETS)
        self.assertEqual(Event.objects.get(id=r.data["id"]).ticket_url, TICKETS)

    def test_can_be_created_without_it(self):
        r = self.as_user(self.artist).post(URL, self.payload(), format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["ticket_url"], "")

    def test_is_sent_on_edit_and_can_be_cleared(self):
        client = self.as_user(self.manager)
        r = client.patch(f"{URL}{self.published.id}/", {"ticket_url": TICKETS}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["ticket_url"], TICKETS)
        r = client.patch(f"{URL}{self.published.id}/", {"ticket_url": ""}, format="json")
        self.assertEqual(r.data["ticket_url"], "")

    def test_appears_in_the_list(self):
        Event.objects.filter(id=self.published.id).update(ticket_url=TICKETS)
        row = next(e for e in self.client.get(URL).data["results"] if e["id"] == str(self.published.id))
        self.assertEqual(row["ticket_url"], TICKETS)

    def test_invalid_or_too_long_urls_are_rejected(self):
        client = self.as_user(self.artist)
        for bad in ("no es una url", "javascript:alert(1)", "ftp://archivos.example.com/entradas", "https://x.example/" + "a" * 500):
            r = client.post(URL, self.payload(ticket_url=bad), format="json")
            self.assertEqual(r.status_code, 400, bad)
            self.assertIn("ticket_url", r.data)
