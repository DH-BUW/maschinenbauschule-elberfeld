(() => {
  const normalize = (value) => value
    .toLocaleLowerCase('de')
    .replace(/(^|\s)pr\.?(?=\s|$)/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  const parseDuration = (value) => {
    const text = value.trim().replace(',', '.');
    const mixed = text.match(/^(\d+)\s+(\d+)\/(\d+)$/);
    if (mixed && Number(mixed[3]) !== 0) {
      return Number(mixed[1]) + Number(mixed[2]) / Number(mixed[3]);
    }
    const fraction = text.match(/^(\d+)\/(\d+)$/);
    if (fraction && Number(fraction[2]) !== 0) {
      return Number(fraction[1]) / Number(fraction[2]);
    }
    const number = Number.parseFloat(text);
    return Number.isFinite(number) ? number : null;
  };

  const addOptions = (select, values, format = (value) => value) => {
    if (!select) return;
    [...new Set(values.filter(Boolean))].forEach((value) => {
      const option = document.createElement('option');
      option.value = value;
      option.textContent = format(value);
      select.append(option);
    });
  };

  const setupStudentTable = () => {
    const table = document.querySelector('#students-table');
    if (!table) return;
    const body = table.tBodies[0];
    const rows = [...body.rows];
    const byId = (id) => document.getElementById(id);
    const cells = (column) => rows.map((row) => row.cells[column]?.textContent.trim() || '');
    const sortedUnique = (values, numeric = false) => [...new Set(values.filter(Boolean))]
      .sort((a, b) => numeric ? Number(a) - Number(b) : a.localeCompare(b, 'de', { numeric: true }));

    addOptions(byId('filter-faith'), sortedUnique(cells(3).map(normalize)), (value) => value);
    addOptions(byId('filter-place'), sortedUnique(cells(5)));
    addOptions(byId('filter-education'), sortedUnique(cells(9)));

    const birthYears = sortedUnique(rows.map((row) => row.dataset.birthYear), true);
    addOptions(byId('filter-year-from'), birthYears);
    addOptions(byId('filter-year-to'), birthYears);

    const durations = sortedUnique(rows.map((row) => {
      const duration = parseDuration(row.dataset.duration || '');
      return duration === null ? '' : String(duration);
    }), true);
    addOptions(byId('filter-duration-from'), durations, (value) => `${value} Monate`);
    addOptions(byId('filter-duration-to'), durations, (value) => `${value} Monate`);

    const entryDates = rows.map((row) => row.dataset.entryDate || '');
    addOptions(byId('filter-entry-day'), sortedUnique(entryDates.map((date) => date.slice(8, 10))), (value) => value);
    addOptions(byId('filter-entry-month'), sortedUnique(entryDates.map((date) => date.slice(5, 7)), true), (value) => value);
    addOptions(byId('filter-entry-year'), sortedUnique(entryDates.map((date) => date.slice(0, 4)), true));

    const filters = [
      'student-search', 'filter-name', 'filter-faith', 'filter-year-from', 'filter-year-to',
      'filter-place', 'filter-education', 'filter-duration-from', 'filter-duration-to',
      'filter-entry-day', 'filter-entry-month', 'filter-entry-year', 'filter-note'
    ].map(byId).filter(Boolean);
    const resultCount = byId('student-result-count');

    const applyFilters = () => {
      const value = (id) => byId(id)?.value || '';
      const all = normalize(value('student-search'));
      const name = normalize(value('filter-name'));
      const faith = normalize(value('filter-faith'));
      const birthFrom = Number(value('filter-year-from'));
      const birthTo = Number(value('filter-year-to'));
      const place = normalize(value('filter-place'));
      const education = normalize(value('filter-education'));
      const durationFrom = Number(value('filter-duration-from'));
      const durationTo = Number(value('filter-duration-to'));
      const day = value('filter-entry-day');
      const month = value('filter-entry-month');
      const year = value('filter-entry-year');
      const note = normalize(value('filter-note'));
      let visible = 0;

      rows.forEach((row) => {
        const rowText = normalize(row.textContent);
        const birthYear = Number(row.dataset.birthYear);
        const duration = parseDuration(row.dataset.duration || '');
        const entryDate = row.dataset.entryDate || '';
        const matches = (!all || rowText.includes(all))
          && (!name || normalize(row.cells[2].textContent).includes(name))
          && (!faith || normalize(row.cells[3].textContent) === faith)
          && (!value('filter-year-from') || birthYear >= birthFrom)
          && (!value('filter-year-to') || birthYear <= birthTo)
          && (!place || normalize(row.cells[5].textContent) === place)
          && (!education || normalize(row.cells[9].textContent) === education)
          && (!value('filter-duration-from') || (duration !== null && duration >= durationFrom))
          && (!value('filter-duration-to') || (duration !== null && duration <= durationTo))
          && (!day || entryDate.slice(8, 10) === day)
          && (!month || entryDate.slice(5, 7) === month)
          && (!year || entryDate.slice(0, 4) === year)
          && (!note || normalize(row.cells[11].textContent).includes(note));
        row.hidden = !matches;
        if (matches) visible += 1;
      });

      if (resultCount) resultCount.textContent = `${visible} von ${rows.length} Schülern`;
    };

    filters.forEach((input) => input.addEventListener('input', applyFilters));
    filters.forEach((input) => input.addEventListener('change', applyFilters));

    let sortState = { column: -1, direction: 1 };
    table.querySelectorAll('[data-sort-column]').forEach((button) => {
      button.addEventListener('click', () => {
        const column = Number(button.dataset.sortColumn);
        const direction = sortState.column === column ? -sortState.direction : 1;
        sortState = { column, direction };
        [...body.rows].sort((a, b) => {
          const first = a.cells[column]?.textContent.trim() || '';
          const second = b.cells[column]?.textContent.trim() || '';
          return first.localeCompare(second, 'de', { numeric: true, sensitivity: 'base' }) * direction;
        }).forEach((row) => body.append(row));
        table.querySelectorAll('[data-sort-column] span').forEach((icon) => {
          icon.textContent = '↕';
        });
        table.querySelectorAll('thead th').forEach((header) => {
          header.removeAttribute('aria-sort');
        });
        button.querySelector('span').textContent = direction === 1 ? '↑' : '↓';
        button.closest('th').setAttribute('aria-sort', direction === 1 ? 'ascending' : 'descending');
        applyFilters();
      });
    });

    applyFilters();
  };

  const setupDataSearch = () => {
    const search = document.getElementById('data-search');
    const cards = [...document.querySelectorAll('.data-card')];
    const noResults = document.getElementById('data-no-results');
    if (!search) return;
    const filter = () => {
      const query = normalize(search.value);
      let visible = 0;
      cards.forEach((card) => {
        const matches = normalize(card.dataset.searchText || '').includes(query);
        card.hidden = !matches;
        if (matches) visible += 1;
      });
      if (noResults) noResults.hidden = visible > 0;
    };
    search.addEventListener('input', filter);
  };

  const setupStudentMap = () => {
    const container = document.getElementById('student-map');
    if (!container) return;
    if (!window.L || !L.markerClusterGroup) {
      container.textContent = 'Die Karte konnte nicht geladen werden. Bitte prüfen Sie die Verbindung zum Kartendienst.';
      return;
    }

    const students = Array.isArray(window.studentMapData) ? window.studentMapData : [];
    const map = L.map(container).setView([51.3, 7.2], 6);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '© OpenStreetMap contributors'
    }).addTo(map);
    map.createPane('routeLinePane').style.zIndex = '450';
    map.createPane('routeMarkerPane').style.zIndex = '650';
    const markersByType = {
      birth: L.markerClusterGroup(),
      residence: L.markerClusterGroup(),
      father: L.markerClusterGroup()
    };
    const studentMarkers = [];
    const locationsByStudent = new Map();
    const routes = [];
    const routeGroups = {
      birth: L.layerGroup(),
      father: L.layerGroup()
    };
    const layerVisibility = {
      birth: document.querySelector('[data-location-layer="birth"]')?.checked !== false,
      residence: document.querySelector('[data-location-layer="residence"]')?.checked !== false,
      father: document.querySelector('[data-location-layer="father"]')?.checked !== false
    };
    let mode = 'student';
    let selectedStudent = null;
    let selectedPlace = null;
    const studentLink = document.getElementById('map-student-link');
    const routeStatus = document.getElementById('map-route-status');
    let colocatedRouteCount = 0;

    const focusLocations = (locations) => {
      const points = locations.map((location) => [Number(location.lat), Number(location.long)]);
      if (!points.length) return;
      if (points.length === 1) {
        map.setView(points[0], Math.max(map.getZoom(), 9));
      } else {
        map.fitBounds(L.latLngBounds(points).pad(0.2), { maxZoom: 9, padding: [40, 40] });
      }
    };

    const matchesSelection = (student) => {
      if (mode === 'student' && selectedStudent) return student.id === selectedStudent.id;
      if (mode === 'place' && selectedPlace) return student.placeId === selectedPlace;
      return true;
    };

    const refreshMapLayers = () => {
      Object.entries(markersByType).forEach(([type, group]) => {
        group.clearLayers();
        if (layerVisibility[type]) {
          studentMarkers.forEach(({ marker, student }) => {
            if (student.type === type && matchesSelection(student)) group.addLayer(marker);
          });
          if (!map.hasLayer(group)) map.addLayer(group);
        } else if (map.hasLayer(group)) {
          map.removeLayer(group);
        }
      });

      Object.entries(routeGroups).forEach(([type, group]) => {
        group.clearLayers();
        if (layerVisibility[type] && layerVisibility.residence) {
          routes.forEach((route) => {
            const matchesRoute = mode === 'student' && selectedStudent
              ? route.student.id === selectedStudent.id
              : mode === 'place' && selectedPlace
                ? route.placeIds.includes(selectedPlace)
                : true;
            if (route.kind === type && matchesRoute) {
              group.addLayer(route.line).addLayer(route.arrow);
            }
          });
          if (!map.hasLayer(group)) map.addLayer(group);
        } else if (map.hasLayer(group)) {
          map.removeLayer(group);
        }
      });
    };

    const updateSelection = () => {
      refreshMapLayers();

      if (studentLink) {
        const showLink = mode === 'student' && selectedStudent;
        studentLink.classList.toggle('is-visible', Boolean(showLink));
        if (showLink) {
          studentLink.href = selectedStudent.href;
          studentLink.textContent = `Mehr zu ${selectedStudent.name} →`;
        } else {
          studentLink.removeAttribute('href');
          studentLink.textContent = '';
        }
      }
    };

    students.forEach((student) => {
      const latitude = Number(student.lat);
      const longitude = Number(student.long);
      if (!Number.isFinite(latitude) || !Number.isFinite(longitude)
          || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return;
      const marker = L.marker([latitude, longitude], {
        icon: L.divIcon({
          className: `map-marker map-marker--${student.type}`,
          iconSize: [14, 14],
          iconAnchor: [7, 7]
        })
      });
      marker.bindTooltip(() => {
        const label = document.createElement('span');
        label.textContent = `${student.name} — ${student.place}`;
        return label;
      });
      marker.on('click', () => {
        if (mode === 'none') return;
        selectedStudent = student;
        if (mode === 'place') selectedPlace = student.placeId;
        else selectedPlace = null;
        updateSelection();
        if (mode === 'student') focusLocations(locationsByStudent.get(student.id) || [student]);
      });
      studentMarkers.push({ marker, student });
      if (!locationsByStudent.has(student.id)) locationsByStudent.set(student.id, []);
      locationsByStudent.get(student.id).push(student);
    });

    const distanceInKm = (first, second) => {
      const radians = (degrees) => degrees * Math.PI / 180;
      const latitudeDelta = radians(Number(second.lat) - Number(first.lat));
      const longitudeDelta = radians(Number(second.long) - Number(first.long));
      const latitude1 = radians(Number(first.lat));
      const latitude2 = radians(Number(second.lat));
      const a = Math.sin(latitudeDelta / 2) ** 2
        + Math.cos(latitude1) * Math.cos(latitude2) * Math.sin(longitudeDelta / 2) ** 2;
      const bounded = Math.min(1, Math.max(0, a));
      return 6371 * 2 * Math.atan2(Math.sqrt(bounded), Math.sqrt(1 - bounded));
    };

    const addRoute = (origin, destination, kind) => {
      const start = [Number(origin.lat), Number(origin.long)];
      const end = [Number(destination.lat), Number(destination.long)];
      const distance = distanceInKm(origin, destination);
      if (distance < 0.01) {
        colocatedRouteCount += 1;
        return;
      }
      const radians = (degrees) => degrees * Math.PI / 180;
      const latitude1 = radians(start[0]);
      const latitude2 = radians(end[0]);
      const longitudeDelta = radians(end[1] - start[1]);
      const bearing = Math.atan2(
        Math.sin(longitudeDelta) * Math.cos(latitude2),
        Math.cos(latitude1) * Math.sin(latitude2)
          - Math.sin(latitude1) * Math.cos(latitude2) * Math.cos(longitudeDelta)
      ) * 180 / Math.PI;
      const tooltip = `${origin.name}: ${origin.place} → ${destination.place} (${distance.toFixed(1)} km)`;
      const line = L.polyline([start, end], {
        pane: 'routeLinePane',
        className: `movement-line movement-line--${kind}`,
        color: kind === 'birth' ? '#188977' : '#c2410c',
        weight: 4,
        opacity: 0.95,
        lineCap: 'round',
        lineJoin: 'round'
      }).bindTooltip(tooltip, { sticky: true });
      const arrow = L.marker([start[0] + (end[0] - start[0]) * 0.7, start[1] + (end[1] - start[1]) * 0.7], {
        pane: 'routeMarkerPane',
        title: tooltip,
        icon: L.divIcon({
          className: `movement-arrow movement-arrow--${kind}`,
          html: `<span aria-hidden="true" style="transform:rotate(${bearing - 90}deg)">➤</span>`,
          iconSize: [24, 24],
          iconAnchor: [12, 12]
        })
      }).bindTooltip(tooltip, { sticky: true });
      const selectRoute = () => {
        if (mode === 'none') return;
        selectedStudent = origin;
        if (mode === 'place') selectedPlace = destination.placeId;
        else selectedPlace = null;
        updateSelection();
        if (mode === 'student') focusLocations([origin, destination]);
      };
      line.on('click', selectRoute);
      arrow.on('click', selectRoute);
      routes.push({ line, arrow, student: origin, placeIds: [origin.placeId, destination.placeId], kind });
    };

    locationsByStudent.forEach((locations) => {
      const birthplace = locations.find((location) => location.type === 'birth');
      const residence = locations.find((location) => location.type === 'residence');
      const fatherResidence = locations.find((location) => location.type === 'father');
      if (birthplace && residence) addRoute(birthplace, residence, 'birth');
      if (fatherResidence && residence) addRoute(fatherResidence, residence, 'father');
    });
    if (routeStatus) {
      routeStatus.textContent = routes.length
        ? `${routes.length} Bewegungsverbindungen mit unterschiedlichen Ortskoordinaten sind eingezeichnet. ${colocatedRouteCount} weitere Verbindungen liegen bei 0 km direkt auf demselben Ort.`
        : 'Für die angezeigten Daten liegen keine Bewegungsverbindungen zwischen unterschiedlichen Ortskoordinaten vor.';
    }

    document.querySelectorAll('input[data-map-mode]').forEach((input) => {
      input.addEventListener('change', () => {
        if (!input.checked) return;
        mode = input.value;
        if (mode === 'none') {
          selectedStudent = null;
          selectedPlace = null;
        } else if (mode === 'place' && selectedStudent) {
          selectedPlace = selectedStudent.placeId;
        } else {
          selectedPlace = null;
        }
        updateSelection();
      });
    });
    const clearSelection = () => {
      selectedStudent = null;
      selectedPlace = null;
      updateSelection();
    };
    document.getElementById('map-clear-selection')?.addEventListener('click', clearSelection);
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') clearSelection();
    });

    document.querySelectorAll('[data-location-layer]').forEach((checkbox) => {
      checkbox.addEventListener('change', () => {
        const type = checkbox.dataset.locationLayer;
        if (!Object.prototype.hasOwnProperty.call(layerVisibility, type)) return;
        layerVisibility[type] = checkbox.checked;
        updateSelection();
      });
    });

    updateSelection();
  };

  setupStudentTable();
  setupDataSearch();
  setupStudentMap();
})();
