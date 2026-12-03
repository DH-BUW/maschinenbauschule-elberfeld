function normalizeSearch(text) {
    return text.toLocaleLowerCase("de")
        .normalize("NFD")
        .replace(/\p{M}/gu, "")
        .replace(/ß/g, "ss");
}

const table = document.querySelector("#schueler-table");
const form = document.querySelector("#schueler-filter");
const search = document.querySelector("#schueler-suche");
const birthplace = document.querySelector("#schueler-geburtsort");
const entryYear = document.querySelector("#schueler-eintrittsjahr");
const reset = document.querySelector("#schueler-reset");
const result = document.querySelector("#schueler-treffer");
const missing = "__missing__";

const tableBody = table.tBodies[0];
const rows = Array.from(tableBody.rows, (element) => {
    const cells = Array.from(element.cells);
    const values = cells.map((cell) => cell.textContent.trim());
    return {
        element,
        search: normalizeSearch([...values, element.dataset.placeLabel].join(" ")),
        sortValues: cells.map((cell, index) => cell.dataset.sort ?? (values[index] === "—" ? "" : values[index])),
        place: element.dataset.place || missing,
        placeLabel: element.dataset.placeLabel || "Ohne Geburtsort",
        years: element.dataset.entryYears.match(/\S+/g) ?? [missing],
    };
});

const placeOrder = new Intl.Collator("de");
const columnOrder = new Intl.Collator("de", { numeric: true });
const places = new Map(rows.map(({ place, placeLabel }) => [place, placeLabel]));
for (const [value, label] of [...places].sort((a, b) => placeOrder.compare(a[1], b[1]))) {
    if (value !== missing) birthplace.add(new Option(label, value));
}
if (places.has(missing)) birthplace.add(new Option(places.get(missing), missing));

const years = new Set(rows.flatMap((row) => row.years));
for (const year of [...years].filter((year) => year !== missing).sort((a, b) => a - b)) {
    entryYear.add(new Option(year, year));
}
if (years.has(missing)) entryYear.add(new Option("Ohne Eintrittsjahr", missing));

function filterRows() {
    const terms = normalizeSearch(search.value).match(/\d+(?:[.-]\d+)+|[\p{L}\p{N}]+/gu) ?? [];
    let matches = 0;
    for (const row of rows) {
        const visible = terms.every((term) => row.search.includes(term))
            && (!birthplace.value || row.place === birthplace.value)
            && (!entryYear.value || row.years.includes(entryYear.value));
        row.element.hidden = !visible;
        if (visible) matches += 1;
    }

    result.textContent = matches
        ? `${matches} von ${rows.length} Einträgen`
        : "Keine Einträge gefunden.";
}

let sortColumn = 0;
let ascending = true;
const sortButtons = Array.from(table.tHead.rows[0].cells, (header, column) => {
    const label = header.textContent.trim();
    const button = document.createElement("button");
    button.type = "button";
    button.className = "schueler-sort";
    button.addEventListener("click", () => {
        ascending = column === sortColumn ? !ascending : true;
        sortColumn = column;

        const sorted = [...rows].sort((left, right) => {
            const a = left.sortValues[column];
            const b = right.sortValues[column];
            if (!a || !b) return Number(!a) - Number(!b);
            return (ascending ? 1 : -1) * columnOrder.compare(a, b);
        });
        tableBody.append(...sorted.map((row) => row.element));
        updateSortButtons();
    });
    header.append(" ", button);
    return { header, label, button };
});

function updateSortButtons() {
    sortButtons.forEach(({ header, label, button }, column) => {
        const active = column === sortColumn;
        if (active) {
            header.setAttribute("aria-sort", ascending ? "ascending" : "descending");
        } else {
            header.removeAttribute("aria-sort");
        }
        button.textContent = active ? (ascending ? "↑" : "↓") : "↕";
        const action = `Nach ${label} ${active && ascending ? "absteigend" : "aufsteigend"} sortieren`;
        button.setAttribute("aria-label", action);
        button.title = action;
    });
}

search.addEventListener("input", filterRows);
birthplace.addEventListener("change", filterRows);
entryYear.addEventListener("change", filterRows);
form.addEventListener("submit", (event) => {
    event.preventDefault();
    filterRows();
});
reset.addEventListener("click", () => {
    form.reset();
    filterRows();
});

filterRows();
updateSortButtons();
form.hidden = false;
result.hidden = false;
