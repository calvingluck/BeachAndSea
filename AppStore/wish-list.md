# Wish list

Random ideas that may be worth investigating. **Low priority:** nothing here is planned for a release. Planned work
is in [tester-feedback-todo.md](tester-feedback-todo.md) (1.1) and [after-release-checklist.md](after-release-checklist.md).

- [ ] **NOAA Weather Radio alerts without internet: receive-only test** (user, December 23, 2026). A Raspberry Pi
  with a USB radio receiver (RTL-SDR) decodes NOAA Weather Radio's digital alert codes (SAME, 162.400–162.550 MHz)
  and could pass them to Beach and Sea over a boat's Wi-Fi. Receiving needs no transmitting license; open-source
  decoders exist ([sameold](https://github.com/cbs228/sameold)).
  - **Test first, at home, with no app changes:** log what the Pi decodes for a few weeks and compare it with the
    NWS alerts for Newport.
  - **Limit:** the [codes](https://www.weather.gov/nwr/eventcodes) cover tsunami, coastal flood, high wind and
    special marine warnings, but not sneaker waves, high surf, rip currents, gales or hazardous seas. It would add
    to internet alerts, never replace them, and the app would have to say so.
  - **Considered and not recommended:** an HF relay of NOAA data from the coast. Amateur rules (47 CFR 97.113) ban
    broadcasting and regular weather forecast retransmissions, marine channels need separate licensing, and few
    vessels could receive it.
