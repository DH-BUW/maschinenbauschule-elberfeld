<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://www.w3.org/1999/xhtml"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                xmlns:html-components="http://www.w3.org/1999/xhtml/components"
                xmlns:html="http://www.w3.org/1999/xhtml"
                xmlns:iiif="http://www.dh.uni-wuppertal/ns/schueler/iiif"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:pages="http://www.dh.uni-wuppertal/ns/schueler/pages"
                xmlns:path="http://www.dh.uni-wuppertal/ns/schueler/path"
                xmlns:persons="http://www.dh.uni-wuppertal/ns/schueler/persons"
                xmlns:local="http://www.dh.uni-wuppertal/ns/schueler/local"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:tei="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="#all" version="3.0">
    
    <xsl:output method="html"/>
    
    <!-- path.xslt is imported here; so we can use the functions defined there -->
    <xsl:import href="components.xslt"/>
    <xsl:import href="iiif.xslt"/>
    
    <xsl:import href="persons.xslt"/>
    
    <xsl:variable name="self" select="document('')/*/xsl:template" as="element(xsl:template)*"/>
    
    <!--
         This named template will create the content for a page, when it's called
         it will use all templates defined in **this** xslt-stylesheets.
         
         It uses some 'magic' to match xsl:templates itself instead of the
         provided xml-context.
         
         See https://stackoverflow.com/questions/5656129/xslt-call-template-with-dynamic-qname
         for more details on this approach.
         
         For parameters see below.
    -->
    
    <xsl:template name="create-page">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:message select="'Will create page: **' || $page/@key || '** saved as ' || $context"/>
        <xsl:result-document method="html" href="{$context}">
            <xsl:choose>
                <xsl:when
                    test="$self[@name = $page/@key] or $self[@name = $page/@dynamic-view] or $self[@name = $page/@name]">
                    <xsl:apply-templates
                        select="($self[@name = $page/@key], $self[@name = $page/@dynamic-view], $self[@name = $page/@name])[1]">
                        <xsl:with-param name="context" select="$context" as="xs:string"/>
                        <xsl:with-param name="data" select="$data"
                                        as="map(xs:string, document-node())"/>
                        <xsl:with-param name="img-path" select="$img-path" as="xs:string"/>
                        <xsl:with-param name="output-dir" select="$output-dir" as="xs:string"/>
                        <xsl:with-param name="page" select="$page" as="element(pages:page)"/>
                        <xsl:with-param name="pages" select="$pages" as="element(pages:pages)"/>
                        <xsl:with-param name="page-title" select="$page-title" as="xs:string"/>
                        <xsl:with-param name="stylesheets" select="$stylesheets" as="xs:string"/>
                    </xsl:apply-templates>
                    <xsl:message
                        select="'Specific content templates successfully applied to **' || ($page/@key, $page/@name)[1] || '**'"
                        />
                </xsl:when>
                <!-- If no specific template for a page is found, the page named 'default-content' will be applied -->
                <xsl:otherwise>
                    <xsl:message
                        select="'Seems like there are no content templates for **' || ($page/@key, $page/@name)[1] || '**, applyling default content template.'"/>
                    <xsl:apply-templates select="$self[@name = 'default-content']">
                        <xsl:with-param name="context" select="$context" as="xs:string"/>
                        <xsl:with-param name="img-path" select="$img-path" as="xs:string"/>
                        <xsl:with-param name="output-dir" select="$output-dir" as="xs:string"/>
                        <xsl:with-param name="page" select="$page" as="element(pages:page)"/>
                        <xsl:with-param name="pages" select="$pages" as="element(pages:pages)"/>
                        <xsl:with-param name="page-title" select="$page-title" as="xs:string"/>
                        <xsl:with-param name="stylesheets" select="$stylesheets" as="xs:string"/>
                    </xsl:apply-templates>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:result-document>
    </xsl:template>
    
    
    <!--
         The fallback template, when not specific content-template was
         found.
         
         @param $context The path of the current file to produce.
         @param $img-path The path to the image-folder.
         @param $output-dir The path to the output-dir.
         @param $page The current context as element(pages:page)
         @param $pages The structure of the application as element(pages:pages)
         @param $page-title The title of the application / the current page.
         @param $stylesheets Path of stylesheets, which should be included from the static folder.
    -->
    <xsl:template match="xsl:template[@name = 'default-content']" name="default-content">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="default-content" as="element(html:main)">
            <main class="container">
                <h1>
                    <xsl:value-of select="$page/@key"/>
                </h1>
                <p>Noch kein Inhalt vorhanden für Seite: <xsl:value-of
                        select="($page/@name | $page/@key)[1]"/></p>
            </main>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" select="$default-content"/>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path)"/>
        </xsl:call-template>
    </xsl:template>
    
    <!--
         The template for the start-page / index-page.
         
         @param $context The path of the current file to produce.
         @param $img-path The path to the image-folder.
         @param $output-dir The path to the output-dir.
         @param $page The current context as element(pages:page)
         @param $pages The structure of the application as element(pages:pages)
         @param $page-title The title of the application / the current page.
         @param $stylesheets Path of stylesheets, which should be included from the static folder.
    -->
    <xsl:template match="xsl:template[@name = 'index']" name="index">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="volumes" as="array(map(xs:string, xs:string))" select="[
                map { 'number': '1,1', 'dep': 'Tiefbau', 'period': '1898–1920', 'signature': '110300030007', 'students': '865', 'img': 'Band_1_1_cover.jpg' },
                map { 'number': '1,2', 'dep': 'Tiefbau', 'period': '1920–1938', 'signature': '110300030006', 'students': '985', 'img': 'Band_1_2_cover.jpg' },
                map { 'number': '2,1', 'dep': 'Hochbau', 'period': '1900–1920', 'signature': '110300030008', 'students': '820', 'img': 'Band_2_1_cover.jpg' },
                map { 'number': '2,2', 'dep': 'Hochbau', 'period': '1914–1934', 'signature': '110300030009', 'students': '906' , 'img': 'Band_2_2_cover.jpg' },
                map { 'number': '3,1', 'dep': 'Metallbau', 'period': '1900–1913', 'signature': '110300030010', 'students': '1150', 'img': 'Band_3_1_cover.jpg' },
                map { 'number': '3,2', 'dep': 'Metallbau', 'period': '1913–1943', 'signature': '110300030011', 'students': '284', 'img': 'Band_3_2_cover.jpg' }
            ]"/>
        <xsl:variable name="default-content" as="element(html:main)">
            <main class="container">
                <h2>
                    <xsl:value-of select="$page-title"/>
                </h2>
                <p>
                    Zu den Vorgängereinrichtungen der <a href="https://www.uni-wuppertal.de/">Bergischen Universität Wuppertal (BUW)</a> gehört die zunächst
                    <i>königliche Maschinenbauschule</i> in zunächst <i>Elberfeld Barmen</i>, später Wuppertal.
                    Von dieser Anstalt sind insgesamt sechs Bände (Matrikel) überliefert, die sich heute im Archiv der BUW befinden.
                    <a href="{path:get-relative-path($context, path:construct-file-name($pages/pages:page[@key = 'about'], $output-dir))}" title="Über das Projekt">Mehr erfahren</a>
                </p>
                <div class="img-card-grid">
                    <xsl:for-each select="array:flatten($volumes)">
                        <xsl:variable name="dep" as="xs:string" select="map:get(., 'number')"/>
                        <xsl:variable name="title" as="xs:string" select="'Cover Band ' || $dep"/>
                        <xsl:variable name="volume-page" as="element(pages:page)?" select="$pages//pages:page[contains(@name, $dep)][not(@menu-only)]"/>
                        <xsl:variable name="card-img">
                            <figure><img class="{if (exists($volume-page)) then 'is-available' else 'not-ready'}"
                                             src="{path:get-relative-path($context, path:join(($img-path, map:get(., 'img'))))}" alt="{$title}" title="{$title}"/>
                            </figure>
                        </xsl:variable>
                        <article>
                            <header>
                                <h4>
                                    <xsl:value-of select="'Band ' || map:get(., 'number')"/>
                                </h4>
                            </header>
                            <xsl:choose>
                                <xsl:when test="exists($volume-page)">
                                    <a href="{
                                        path:get-relative-path(
                                            $context,
                                            path:join(
                                                ($volume-page/ancestor::pages:page[@key] ! ./@key, $volume-page/@key)
                                            )
                                        )}"
                                       title="{'Details Band '  || $dep}"
                                        >
                                        <xsl:sequence select="$card-img"/>
                                    </a>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:sequence select="$card-img"/>
                                </xsl:otherwise>
                            </xsl:choose>
                            <footer>
                                <ul>
                                    <li>
                                        <xsl:value-of select="'Abteilung ' || $dep "/>
                                    </li>
                                    <li>
                                        <xsl:value-of select="'Laufzeit ' || map:get(., 'period')"/>
                                    </li>
                                    <li>
                                        <xsl:value-of select="'Signatur ' || map:get(., 'signature')"/>
                                    </li>
                                    <li>
                                        <xsl:value-of select="'Schüler ' || map:get(., 'students')"/>
                                    </li>
                                </ul>
                            </footer>
                        </article>
                    </xsl:for-each>
                </div>
            </main>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" select="$default-content"/>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path)"/>
        </xsl:call-template>
    </xsl:template>
    
    <!--
         Template for birth places.
         
         @param $context The path of the current file to produce.
         @param $data The TEI-XML loaded data.
         @param $img-path The path to the image-folder.
         @param $output-dir The path to the output-dir.
         @param $page The current context as element(pages:page)
         @param $pages The structure of the application as element(pages:pages)
         @param $page-title The title of the application / the current page.
         @param $stylesheets Path of stylesheets, which should be included from the static folder.
    -->
    <xsl:template match="xsl:template[@name = 'geburtsorte']" name="geburtsorte">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="style-files" as="xs:string+"
            select="($stylesheets, 'https://unpkg.com/leaflet@1.7.1/dist/leaflet.css', 'https://unpkg.com/leaflet.markercluster@1.4.1/dist/MarkerCluster.css', 'https://unpkg.com/leaflet.markercluster@1.4.1/dist/MarkerCluster.Default.css')"/>
        <!-- ToDo: Needs refinement, at the moment just birth places are
             tagged as a place, but in future versions the approach
             may break / return wrong results -->
        <xsl:variable name="places" as="element(tei:place)+" select="
            map:for-each($data, function ($_, $value) {
                    $value//tei:place[parent::tei:listPlace]
                })"/>
        <xsl:variable name="places-as-map" as="map(*)+">
            <xsl:for-each select="$places[tei:geo]">
                <xsl:variable name="coordinates" as="xs:string+" select="./tei:geo => tokenize(' ')"/>
                <xsl:map>
                    <xsl:map-entry key="'place_id'" select="./@xml:id/data(.)"/>
                    <xsl:map-entry key="'name'" select="./tei:placeName/text()"/>
                    <xsl:map-entry key="'lat'" select="$coordinates[1]"/>
                    <xsl:map-entry key="'long'" select="$coordinates[2]"/>
                </xsl:map>
            </xsl:for-each>
        </xsl:variable>
        <xsl:variable name="leaflet-scripts" as="element(html:script)+">
            <script src="https://unpkg.com/leaflet@1.7.1/dist/leaflet.js"/>
            <script src="https://unpkg.com/leaflet.markercluster@1.4.1/dist/leaflet.markercluster.js"/>
        </xsl:variable>
        <xsl:variable name="page-script" as="element(html:script)">
            <script>
                const places = <xsl:value-of select="
                    '[' || string-join(for $p in $places-as-map
                        return
                            serialize($p, map {'method': 'json'}), ',') || ']'"/>;
                
                const map = L.map('map').setView([40.7128, -74.006], 2); // Default view
                
                L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
                maxZoom: 19,
                attribution: '© OpenStreetMap contributors',
                }).addTo(map);
                
                const markers = L.markerClusterGroup();
                
                // Function to add markers
                function addMarkers() {
                places.forEach(function (place) {
                const marker = L.marker([place.lat, place.long]);
                marker.bindPopup(`Name: ${place.name} ID: ${place.place_id}`);
                markers.addLayer(marker); // Add the marker to the cluster group
                }
                );
                }
                
                addMarkers();
                
                // Add the marker cluster group to the map
                map.addLayer(markers);
            </script>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $style-files)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main>
                    <header class="container">
                        <h2>
                            <xsl:value-of select="$page/@name"/>
                        </h2>
                    </header>
                    <section class="container-fluid" id="map"/>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path, ($leaflet-scripts, $page-script))"
                />
        </xsl:call-template>
    </xsl:template>
    
    <!--
         Template for list of student.
         
         @param $context The path of the current file to produce.
         @param $data The TEI-XML loaded data.
         @param $img-path The path to the image-folder.
         @param $output-dir The path to the output-dir.
         @param $page The current context as element(pages:page)
         @param $pages The structure of the application as element(pages:pages)
         @param $page-title The title of the application / the current page.
         @param $stylesheets Path of stylesheets, which should be included from the static folder.
    -->
    <xsl:template match="xsl:template[@name = 'schueler']" name="schueler">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="surnames" as="element(tei:surname)*" select="
            map:for-each($data, function ($_, $value) {
                    $value//tei:persName[@type = 'student']/tei:surname
                })"/>
        <xsl:variable name="persons-table" as="map(xs:string, map(xs:string, item()))"
            select="persons:generate-table-entries($surnames, $context)"/>
        <xsl:variable name="table-script" as="element(html:script)">
            <script defer="defer" src="{path:get-relative-path($context, path:join((
                path:extract-filename-and-dir($stylesheets)?dir, 'schueler.js'
            )))}"/>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main class="container">
                    <h2 id="schueler-heading">Verzeichnis der Schüler</h2>
                    <form id="schueler-filter" class="schueler-filter" aria-label="Schülerverzeichnis filtern" hidden="hidden">
                        <label for="schueler-suche">Alle Spalten durchsuchen
                            <input id="schueler-suche" name="suche" type="search"/>
                        </label>
                        <label for="schueler-geburtsort">Geburtsort
                            <select id="schueler-geburtsort" name="geburtsort">
                                <option value="">Alle Geburtsorte</option>
                            </select>
                        </label>
                        <label for="schueler-eintrittsjahr">Eintrittsjahr
                            <select id="schueler-eintrittsjahr" name="eintrittsjahr">
                                <option value="">Alle Eintrittsjahre</option>
                            </select>
                        </label>
                        <button type="button" class="secondary" id="schueler-reset">Zurücksetzen</button>
                    </form>
                    <p id="schueler-treffer" role="status" hidden="hidden"></p>
                    <div class="schueler-table-scroll" role="region" aria-labelledby="schueler-heading" tabindex="0">
                        <table id="schueler-table" aria-labelledby="schueler-heading">
                            <thead>
                                <tr>
                                    <th scope="col">Nachname</th>
                                    <th scope="col">Vorname</th>
                                    <th scope="col">Geburtsdatum</th>
                                    <th scope="col">Geburtsort</th>
                                    <th scope="col">Eintritt</th>
                                    <th scope="col">Lfd. Nr.</th>
                                </tr>
                            </thead>
                            <tbody>
                                <xsl:for-each select="$surnames">
                                    <xsl:sort select="normalize-space(.)" lang="de"/>
                                    <xsl:sort select="string-join(../tei:forename ! normalize-space(.), ' ')" lang="de"/>
                                    <xsl:sequence select="$persons-table(generate-id(.))?row"/>
                                </xsl:for-each>
                            </tbody>
                        </table>
                    </div>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path, $table-script)"/>
        </xsl:call-template>
        <!-- Create a new subpage for each person -->
        <xsl:for-each select="$persons-table => map:keys()">
            <xsl:call-template name="create-page">
                <xsl:with-param name="context"
                    select="$persons-table(.)?file" as="xs:string"/>
                <xsl:with-param name="data" select="$data" as="map(xs:string, document-node())"/>
                <xsl:with-param name="img-path" select="$img-path" as="xs:string"/>
                <xsl:with-param name="output-dir" select="$output-dir" as="xs:string"/>
                <xsl:with-param name="page" select="$persons-table(.)?page"
                                as="element(pages:page)"/>
                <xsl:with-param name="pages" select="$page/ancestor::pages:pages"
                                as="element(pages:pages)"/>
                <xsl:with-param name="page-title" select="$page-title" as="xs:string"/>
                <xsl:with-param name="stylesheets" select="$stylesheets" as="xs:string"/>
            </xsl:call-template>
        </xsl:for-each>
    </xsl:template>
    
    <!--
         Template for student-details.
         
         @param $context The path of the current file to produce.
         @param $data The TEI-XML loaded data.
         @param $img-path The path to the image-folder.
         @param $output-dir The path to the output-dir.
         @param $page The current context as element(pages:page)
         @param $pages The structure of the application as element(pages:pages)
         @param $page-title The title of the application / the current page.
         @param $stylesheets Path of stylesheets, which should be included from the static folder.
    -->
    <xsl:template match="xsl:template[@name = 'schueler-details']" name="schueler-details">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="surname" as="element(tei:surname)" select="
            map:for-each($data, function ($_, $value) {
                    $value//tei:persName[@type = 'student']/tei:surname
                })
            => filter(
                function ($i) {
                    generate-id($i) eq $page/@key
                }
            )"/>
        <xsl:variable name="iiif-img-points" as="xs:string"
            select="iiif:get-points-for-cell-or-row($surname/ancestor::tei:cell)"/>
        <xsl:variable name="img-id" as="xs:string"
            select="iiif:find-image-name($surname/ancestor::tei:cell)"/>
        <xsl:variable name="iiif-img-path" as="xs:string"
            select="iiif:create-url($iiif-host, $image-base, $img-id, $iiif-img-points, 'max', 0)"/>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main class="container">
                    <h2>
                        <xsl:value-of select="$surname/normalize-space()"/>, <xsl:value-of
                            select="$surname/../tei:forename/normalize-space()"/>
                    </h2>
                    <img src="{$iiif-img-path}"/>
                    <section>
                        <h3>Details</h3>
                        <ul>
                            <li>Laufende Nummer: <xsl:value-of
                                    select="normalize-space($surname/ancestor::tei:row/tei:cell[1]/string())"
                                    /></li>
                            <li>Mehr Details dann hier ...</li>
                        </ul>
                    </section>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path)"/>
        </xsl:call-template>
    </xsl:template>
    <xsl:template match="xsl:template[@name = 'konfessionen']" name="konfessionen">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <!-- Inhalte -->
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main class="container">
                    <h2>Konfessionen</h2>
                    <section>
                        <p>Die Konfessionen der Schüler sind durchgehend notiert. Es gibt in den Angaben eine Vielzahl an Bezeichnungsvarianten – z.B.
                            durch die Präzisierung einer staatlichen Zugehörigkeit der Kirche ("kath. preuß."). Denoch lassen sich die Angaben gut zu wenigen Gruppen zusammenfassen.</p>
                        <!-- alle faith-Elemente werden in eine Variable eingelesen -->
                        <xsl:variable name="faiths" as="element(tei:faith)*" select="
                            map:for-each($data, function ($_, $value) {
                                    $value//tei:faith
                                })"/>
                        <xsl:variable name="konf-gesamt" select="count($faiths)"/>
                        <!-- das Attribut n brauche ich, damit ich eine sachlich begründete Reihenfolge der Darstellung erzwingen kann
                             Ich hätte das gerne über das Auslesen von position() gemacht, aber das habe ich nicht hingekriegt (PS)-->
                        <xsl:variable name="konf-label">
                            <local:label key="ev" n="1">Evangelisch</local:label>
                            <local:label key="luth" n="2">Lutherisch</local:label>
                            <local:label key="ref" n="3">Reformiert</local:label>
                            <local:label key="kath" n="4">Katholisch</local:label>
                            <local:label key="isr" n="5">Jüdisch</local:label>
                            <local:label key="diss" n="6">Dissident</local:label>
                        </xsl:variable>
                        <xsl:variable name="konfessionen">
                            <xsl:for-each-group select="$faiths" group-by="@key">
                                <local:konf n="{count(current-group())}" perc="{round((count(current-group()) div $konf-gesamt * 100)*100) div 100}" pos="{$konf-label/local:label[@key=current-grouping-key()]/@n}"><xsl:value-of select="$konf-label/local:label[@key=current-grouping-key()]"/></local:konf>
                            </xsl:for-each-group>
                        </xsl:variable>
                        <div class="grid">
                            <div>
                                <table>
                                    <thead>
                                        <tr>
                                            <th>Konfession</th>
                                            <th style="text-align:right;">Anzahl</th>
                                            <th style="text-align:right;">Prozent</th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        <xsl:for-each select="$konfessionen/local:konf">
                                            <!-- hier greift eben die Sachlogik der Sortierung. Könnte man natürlich auch nach Menge oder Alphabet machen -->
                                            <xsl:sort select="@pos"></xsl:sort>
                                            <tr>
                                                <td><xsl:value-of select="."/></td>
                                                <td style="text-align:right;"><xsl:value-of select="@n"/></td>
                                                <td style="text-align:right;"><xsl:value-of select="@perc"/>%</td>
                                            </tr>
                                        </xsl:for-each>
                                    </tbody>
                                </table>
                            </div>
                            <div>hier bitte den pie chart von Bastian einbinden</div>
                        </div>
                    </section>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path)"/>
        </xsl:call-template>
    </xsl:template>
</xsl:stylesheet>
