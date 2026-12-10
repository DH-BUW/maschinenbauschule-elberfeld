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

    <xsl:function name="local:cell-by-header" as="element(tei:cell)?">
        <xsl:param name="row" as="element(tei:row)"/>
        <xsl:param name="keywords" as="xs:string+"/>
        <xsl:variable name="header" as="element(tei:cell)?"
            select="$row/parent::tei:table/tei:row[1]/tei:cell[
                some $keyword in $keywords satisfies contains(lower-case(normalize-space(string(.))), lower-case($keyword))
            ][1]"/>
        <xsl:sequence select="$row/tei:cell[@n = $header/@n]"/>
    </xsl:function>

    <xsl:function name="local:starts-with-place" as="xs:boolean">
        <xsl:param name="value" as="xs:string?"/>
        <xsl:param name="place-name" as="xs:string"/>
        <xsl:variable name="normalized-value" select="lower-case(normalize-space(string($value)))"/>
        <xsl:variable name="normalized-name" select="lower-case(normalize-space($place-name))"/>
        <xsl:sequence select="
            $normalized-name ne ''
            and starts-with($normalized-value, $normalized-name)
            and (string-length($normalized-value) = string-length($normalized-name)
                or not(matches(substring($normalized-value, string-length($normalized-name) + 1, 1), '[\p{L}\p{N}]')))"/>
    </xsl:function>

    <xsl:function name="local:contains-place-name" as="xs:boolean">
        <xsl:param name="value" as="xs:string?"/>
        <xsl:param name="place-name" as="xs:string"/>
        <xsl:variable name="normalized-value" select="lower-case(normalize-space(string($value)))"/>
        <xsl:variable name="normalized-name" select="lower-case(normalize-space($place-name))"/>
        <xsl:sequence select="
            $normalized-name ne ''
            and (some $position in 1 to (string-length($normalized-value) - string-length($normalized-name) + 1)
                satisfies substring($normalized-value, $position, string-length($normalized-name)) = $normalized-name
                    and ($position = 1 or not(matches(substring($normalized-value, $position - 1, 1), '[\p{L}\p{N}]')))
                    and ($position + string-length($normalized-name) gt string-length($normalized-value)
                        or not(matches(substring($normalized-value, $position + string-length($normalized-name), 1), '[\p{L}\p{N}]'))))"/>
    </xsl:function>

    <xsl:function name="local:place-by-text" as="element(tei:place)?">
        <xsl:param name="value" as="xs:string?"/>
        <xsl:param name="places" as="element(tei:place)*"/>
        <xsl:param name="allow-contained-match" as="xs:boolean"/>
        <xsl:variable name="matching-places" as="element(tei:place)*" select="
            $places[tei:geo][
                local:starts-with-place($value, string(tei:placeName[1]))
                or ($allow-contained-match and local:contains-place-name($value, string(tei:placeName[1])))
            ]"/>
        <xsl:variable name="longest-name" as="xs:integer"
            select="max((0, $matching-places/tei:placeName[1] ! string-length(normalize-space(string(.)))))"/>
        <xsl:variable name="best-matches" as="element(tei:place)*" select="
            $matching-places[string-length(normalize-space(string(tei:placeName[1]))) = $longest-name]"/>
        <xsl:variable name="coordinates" as="xs:string*"
            select="distinct-values($best-matches/tei:geo ! normalize-space(string(.)))"/>
        <xsl:sequence select="if (count($coordinates) = 1) then $best-matches[1] else ()"/>
    </xsl:function>
    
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
                    <a href="{path:get-relative-path($context, $pages//pages:page[@name = 'About']/@key)}" title="Über das Projekt">Mehr erfahren</a>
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
                        <article class="volume-card">
                            <header>
                                <h4>
                                    <xsl:value-of select="'Band ' || map:get(., 'number')"/>
                                </h4>
                            </header>
                            <xsl:choose>
                                <xsl:when test="exists($volume-page)">
                                    <xsl:variable name="volume-target" as="xs:string"
                                        select="path:join(($output-dir, $volume-page/ancestor::pages:page[@key]/@key ! encode-for-uri(.), encode-for-uri($volume-page/@key), 'index.html'))"/>
                                    <a href="{
                                        path:get-relative-path(
                                            $context,
                                            $volume-target
                                        )}"
                                       title="{'Details Band '  || $dep}"
                                        >
                                        <xsl:sequence select="$card-img"/>
                                    </a>
                                    <a class="volume-link" href="{path:get-relative-path($context, $volume-target)}">
                                        Band <xsl:value-of select="map:get(., 'number')"/> ansehen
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

    <xsl:template match="xsl:template[@name = 'band-1-1']" name="band-1-1">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="surfaces" as="element(tei:surface)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:facsimile/tei:surface[tei:graphic/@url]
            })"/>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head" select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav" select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main class="container">
                    <h2><xsl:value-of select="$page/@name"/> — Originalbilder</h2>
                    <p>Die Vorschaubilder führen jeweils zur hochauflösenden Originalansicht.</p>
                    <div class="original-image-list">
                        <xsl:for-each select="$surfaces">
                            <xsl:variable name="image-id" select="string(tei:graphic[1]/@url)"/>
                            <xsl:variable name="image-url" select="iiif:create-url($iiif-host, $image-base, $image-id, 'full', 'max', 0)"/>
                            <figure>
                                <a href="{$image-url}" target="_blank" rel="noopener">
                                    <img src="{$image-url}" loading="lazy" decoding="async"
                                        alt="Originalseite {position()} aus Band 1,1"/>
                                </a>
                                <figcaption>Originalseite <xsl:value-of select="position()"/></figcaption>
                            </figure>
                        </xsl:for-each>
                    </div>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer" select="html-components:create-footer($context, $img-path)"/>
        </xsl:call-template>
    </xsl:template>

    <xsl:template match="xsl:template[@name = 'daten']" name="daten">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="descriptions">
            <local:description key="studienverlaeufe">Ein Überblick über die dokumentierten Studienverläufe und den Ausbildungsweg der Schüler.</local:description>
            <local:description key="konfessionen">Verteilung und Häufigkeit der in den Matrikelbänden verzeichneten Konfessionen.</local:description>
            <local:description key="geburtsjahre">Auswertung der Geburtsjahre der Schüler anhand der eingetragenen Geburtsdaten.</local:description>
            <local:description key="vaeterberufe">Zusammenstellung der Berufe und Tätigkeiten der Väter, soweit sie verzeichnet sind.</local:description>
            <local:description key="vorbildung">Einblicke in die schulische und praktische Vorbildung vor dem Eintritt.</local:description>
            <local:description key="wohnorte">Auswertung der georeferenzierten Schüler- und Väterwohnorte, soweit diese erschlossen sind.</local:description>
        </xsl:variable>
        <xsl:variable name="data-content" as="element(html:main)">
            <main class="container">
                <h2>Daten und Auswertungen</h2>
                <label for="data-search">Auswertungen durchsuchen</label>
                <input id="data-search" type="search" placeholder="Begriff aus Überschrift oder Beschreibung"/>
                <div class="data-card-grid" id="data-card-grid">
                    <xsl:for-each select="$page/pages:page">
                        <xsl:variable name="stat-key" select="string(@key)"/>
                        <xsl:variable name="description" select="$descriptions/local:description[@key = $stat-key]"/>
                        <xsl:variable name="target" as="xs:string"
                            select="path:construct-file-name(., path:join(($output-dir, $page/@key)))"/>
                        <article class="data-card" data-search-text="{lower-case(string-join((@name, $description), ' '))}">
                            <a href="{path:get-relative-path($context, $target)}">
                                <header><h3><xsl:value-of select="@name"/></h3></header>
                                <div class="stat-preview" aria-hidden="true"><span>Auswertung</span></div>
                                <p class="data-card-description"><xsl:value-of select="$description"/></p>
                            </a>
                        </article>
                    </xsl:for-each>
                </div>
                <p id="data-no-results" hidden="hidden">Keine passenden Auswertungen gefunden.</p>
            </main>
        </xsl:variable>
        <xsl:variable name="scripts" as="element(html:script)">
            <script src="{path:get-relative-path($context, path:join(($output-dir, 'static', 'site.js')))}"/>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head" select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav" select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" select="$data-content"/>
            <xsl:with-param name="footer" select="html-components:create-footer($context, $img-path, $scripts)"/>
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
        <!-- Free-text addresses are mapped only to an unambiguous known place. -->
        <xsl:variable name="places" as="element(tei:place)*" select="
            map:for-each($data, function ($_, $value) {
                    $value//tei:place[parent::tei:listPlace]
                })"/>
        <xsl:variable name="rows" as="element(tei:row)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:table/tei:row[.//tei:persName[@type = 'student']]
            })"/>
        <xsl:variable name="surnames" as="element(tei:surname)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:persName[@type = 'student']/tei:surname
            })"/>
        <xsl:variable name="persons-list" as="map(xs:string, map(xs:string, item()))"
            select="persons:generate-list-entries($surnames, $context)"/>
        <xsl:variable name="map-students" as="map(*)*">
            <xsl:for-each select="$rows">
                <xsl:variable name="student" select=".//tei:persName[@type = 'student'][1]"/>
                <xsl:variable name="surname" select="$student/tei:surname"/>
                <xsl:variable name="birth-cell" as="element(tei:cell)?"
                    select="(tei:cell[.//tei:placeName/@ref][1], local:cell-by-header(., 'geburtsort'))[1]"/>
                <xsl:variable name="father-home-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('wohnung des vaters', 'wohnort des vaters'))"/>
                <xsl:variable name="residence-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('wohnung des schülers', 'wohnung des schulers', 'wohnort des schülers'))"/>
                <xsl:variable name="father-home-header" as="element(tei:cell)?"
                    select="parent::tei:table/tei:row[1]/tei:cell[@n = $father-home-cell/@n]"/>
                <xsl:variable name="birth-ref-place" as="element(tei:place)?"
                    select="$places[@xml:id = substring-after($birth-cell//tei:placeName/@ref[1], '#')][tei:geo][1]"/>
                <xsl:variable name="mapped-birthplace" as="element(tei:place)?"
                    select="($birth-ref-place, local:place-by-text(string($birth-cell), $places, false()))[1]"/>
                <xsl:variable name="mapped-residence" as="element(tei:place)?"
                    select="($places[@xml:id = substring-after($residence-cell//tei:placeName/@ref[1], '#')][tei:geo][1],
                        local:place-by-text(string($residence-cell), $places, false()))[1]"/>
                <xsl:variable name="mapped-father-home" as="element(tei:place)?"
                    select="($places[@xml:id = substring-after($father-home-cell//tei:placeName/@ref[1], '#')][tei:geo][1],
                        local:place-by-text(
                            string($father-home-cell), $places,
                            contains(lower-case(normalize-space(string($father-home-header))), 'name')
                                and contains(lower-case(normalize-space(string($father-home-header))), 'wohnort')
                        ))[1]"/>
                <xsl:variable name="location-cells" as="element(tei:cell)*"
                    select="($birth-cell[$mapped-birthplace], $residence-cell[$mapped-residence], $father-home-cell[$mapped-father-home])"/>
                <xsl:for-each select="$location-cells">
                    <xsl:variable name="location-type" select="
                        if (. is $father-home-cell) then 'father'
                        else if (. is $residence-cell) then 'residence'
                        else 'birth'"/>
                    <xsl:variable name="place-id" select="
                        if (. is $birth-cell) then string($mapped-birthplace/@xml:id)
                        else if (. is $residence-cell) then string($mapped-residence/@xml:id)
                        else if (. is $father-home-cell) then string($mapped-father-home/@xml:id)
                        else substring-after(.//tei:placeName/@ref[1], '#')"/>
                    <xsl:variable name="place" select="
                        if (. is $birth-cell) then $mapped-birthplace
                        else if (. is $residence-cell) then $mapped-residence
                        else $mapped-father-home"/>
                    <xsl:if test="$place and $surname">
                        <xsl:variable name="coordinates" select="tokenize(normalize-space($place/tei:geo), '\s+')"/>
                        <xsl:variable name="person-page" as="element(pages:page)"
                            select="$persons-list => map:get(generate-id($surname)) => map:get('page')"/>
                        <xsl:variable name="person-file" as="xs:string"
                            select="path:construct-file-name($person-page, path:join(($output-dir, 'schueler')))"/>
                        <xsl:map>
                            <xsl:map-entry key="'id'" select="generate-id($surname)"/>
                            <xsl:map-entry key="'name'" select="normalize-space(string($student))"/>
                            <xsl:map-entry key="'place'" select="normalize-space(string($place/tei:placeName))"/>
                            <xsl:map-entry key="'placeId'" select="$place-id"/>
                            <xsl:map-entry key="'type'" select="$location-type"/>
                            <xsl:map-entry key="'lat'" select="$coordinates[1]"/>
                            <xsl:map-entry key="'long'" select="$coordinates[2]"/>
                            <xsl:map-entry key="'href'" select="path:get-relative-path($context, $person-file)"/>
                        </xsl:map>
                    </xsl:if>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>
        <xsl:variable name="leaflet-scripts" as="element(html:script)+">
            <script src="https://unpkg.com/leaflet@1.7.1/dist/leaflet.js"/>
            <script src="https://unpkg.com/leaflet.markercluster@1.4.1/dist/leaflet.markercluster.js"/>
        </xsl:variable>
        <xsl:variable name="page-script" as="element(html:script)+">
            <script>
                window.studentMapData = <xsl:value-of select="
                    '[' || string-join(for $student in $map-students
                        return replace(serialize($student, map {'method': 'json'}), '&lt;', '\\u003C'), ',') || ']'"/>;
            </script>
            <script src="{path:get-relative-path($context, path:join(($output-dir, 'static', 'site.js')))}"/>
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
                    <section class="container map-controls">
                        <h3>Orte und Bewegungen</h3>
                        <fieldset class="filter-grid">
                            <label><input type="checkbox" data-location-layer="birth" checked="checked"/> Geburtsort</label>
                            <label title="Eindeutig erkannte Ortsnamen in Adressangaben werden auf Ortsebene kartiert.">
                                <input type="checkbox" data-location-layer="residence" checked="checked"/> Wohnort Schüler
                            </label>
                            <label title="Eindeutig erkannte Wohnorte der Väter werden auf Ortsebene kartiert.">
                                <input type="checkbox" data-location-layer="father" checked="checked"/> Wohnort Vater
                            </label>
                        </fieldset>
                        <fieldset class="map-highlight-controls">
                            <legend>Auswahl hervorheben</legend>
                            <div class="map-control-row">
                                <div class="map-mode-switch" role="radiogroup" aria-label="Auswahl hervorheben">
                                    <label><input type="radio" name="map-mode" value="student" data-map-mode="student" checked="checked"/><span>Schüler</span></label>
                                    <label><input type="radio" name="map-mode" value="place" data-map-mode="place"/><span>Orte</span></label>
                                    <label><input type="radio" name="map-mode" value="none" data-map-mode="none"/><span>Keine</span></label>
                                </div>
                                <button type="button" class="map-clear-selection" id="map-clear-selection" aria-keyshortcuts="Escape" title="Auswahl aufheben (Esc)">
                                    Auswahl aufheben <kbd>Esc</kbd>
                                </button>
                            </div>
                        </fieldset>
                        <p>Freitextadressen werden einem Ortsdatensatz nur bei eindeutig erkanntem Ortsnamen zugeordnet; der Punkt steht nicht für die genaue Straßenadresse. Vorhandene Verbindungen zeigen Luftlinien in Kilometern. Vatergeburtsorte und durchgängige Wohnortwechsel sind nicht ausgewiesen.</p>
                        <p id="map-route-status" class="map-route-status" aria-live="polite"/>
                    </section>
                    <section class="container-fluid" id="map">
                        <div id="student-map" aria-label="Karte der Geburtsorte der Schüler"/>
                        <aside class="map-legend" aria-label="Legende">
                            <strong>Legende</strong>
                            <div><span class="legend-dot birth-dot"/> Geburtsort</div>
                            <div><span class="legend-dot residence-dot"/> Wohnort Schüler</div>
                            <div><span class="legend-dot father-dot"/> Wohnort Vater</div>
                            <div><span class="legend-line birth-route-line"/> Geburtsort → Wohnort</div>
                            <div><span class="legend-line father-route-line"/> Wohnort Vater → Wohnort</div>
                        </aside>
                        <a class="map-selection-link" id="map-student-link"/>
                    </section>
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
        <xsl:variable name="rows" as="element(tei:row)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:table/tei:row[.//tei:persName[@type = 'student']]
            })"/>
        <xsl:variable name="persons-list" as="map(xs:string, map(xs:string, item()))"
            select="persons:generate-list-entries($surnames, $context)"/>
        <xsl:variable name="columns">
            <local:column key="entry" label="Tag des Eintritts"/>
            <local:column key="name" label="Vor- und Zuname"/>
            <local:column key="faith" label="Konfession"/>
            <local:column key="birth" label="Geburtsdatum"/>
            <local:column key="birthplace" label="Geburtsort"/>
            <local:column key="residence" label="Wohnort Schüler"/>
            <local:column key="father-residence" label="Wohnort Vater"/>
            <local:column key="father" label="Name und Stand des Vaters"/>
            <local:column key="education" label="Schulbildung"/>
            <local:column key="duration" label="Dauer der Tätigkeit (Monate)"/>
            <local:column key="remarks" label="Bemerkungen"/>
        </xsl:variable>
        <xsl:variable name="scripts" as="element(html:script)">
            <script src="{path:get-relative-path($context, path:join(($output-dir, 'static', 'site.js')))}"/>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head"
                select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav"
                select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" as="element(html:main)">
                <main class="container">
                    <h2>Verzeichnis der Schüler</h2>
                    <section class="student-controls" aria-label="Schüler filtern">
                        <label for="student-search">Gesamte Tabelle durchsuchen</label>
                        <input id="student-search" type="search" placeholder="Suchbegriff in allen Spalten"/>
                        <div class="filter-grid">
                            <label>Name
                                <input id="filter-name" type="search" placeholder="Name eingeben"/>
                            </label>
                            <label>Konfession
                                <select id="filter-faith"><option value="">Alle Konfessionen</option></select>
                            </label>
                            <label>Geburtsjahr von
                                <select id="filter-year-from"><option value="">Beliebig</option></select>
                            </label>
                            <label>Geburtsjahr bis
                                <select id="filter-year-to"><option value="">Beliebig</option></select>
                            </label>
                            <label>Geburtsort
                                <select id="filter-place"><option value="">Alle Orte</option></select>
                            </label>
                            <label>Schulbildung
                                <select id="filter-education"><option value="">Alle Angaben</option></select>
                            </label>
                            <label>Vorbildung von (Monate)
                                <select id="filter-duration-from"><option value="">Beliebig</option></select>
                            </label>
                            <label>Vorbildung bis (Monate)
                                <select id="filter-duration-to"><option value="">Beliebig</option></select>
                            </label>
                            <label>Eintrittstag
                                <select id="filter-entry-day"><option value="">Alle Tage</option></select>
                            </label>
                            <label>Eintrittsmonat
                                <select id="filter-entry-month"><option value="">Alle Monate</option></select>
                            </label>
                            <label>Eintrittsjahr
                                <select id="filter-entry-year"><option value="">Alle Jahre</option></select>
                            </label>
                            <label>Bemerkung
                                <input id="filter-note" type="search" placeholder="In Bemerkungen suchen"/>
                            </label>
                        </div>
                        <p class="result-count" id="student-result-count" aria-live="polite"/>
                    </section>
                    <div class="table-scroll">
                        <table id="students-table">
                            <thead>
                                <tr>
                                    <th>
                                        <button type="button" class="sort-button" data-sort-column="0" aria-label="Nach laufender Nummer sortieren">
                                            Nr. <span aria-hidden="true">↕</span>
                                        </button>
                                    </th>
                                    <xsl:for-each select="$columns/local:column">
                                        <th>
                                            <button type="button" class="sort-button" data-sort-column="{position()}"
                                                aria-label="Nach {string(@label)} sortieren">
                                                <xsl:value-of select="@label"/> <span aria-hidden="true">↕</span>
                                            </button>
                                        </th>
                                    </xsl:for-each>
                                    <th>Details</th>
                                </tr>
                            </thead>
                            <tbody>
                                <xsl:for-each select="$rows">
                                    <xsl:variable name="row" select="."/>
                                    <xsl:variable name="student" select=".//tei:persName[@type = 'student'][1]"/>
                                    <xsl:variable name="surname" select="$student/tei:surname"/>
                                    <xsl:variable name="person-file" as="xs:string"
                                        select="$persons-list => map:get(generate-id($surname)) => map:get('file')"/>
                                    <xsl:variable name="faith-cell" as="element(tei:cell)?"
                                        select="(tei:cell[.//tei:faith][1], local:cell-by-header(., 'konfession'))[1]"/>
                                    <xsl:variable name="birth-cell" as="element(tei:cell)?"
                                        select="(tei:cell[.//tei:date[@type = 'birth']][1], local:cell-by-header(., 'geburts'))[1]"/>
                                    <xsl:variable name="birthplace-cell" as="element(tei:cell)?"
                                        select="(tei:cell[.//tei:placeName][1], local:cell-by-header(., 'geburtsort'))[1]"/>
                                    <xsl:variable name="entry-cell" as="element(tei:cell)?"
                                        select="(tei:cell[.//tei:date[@type = 'entry']][1], local:cell-by-header(., ('aufnahme', 'eintritt')))[1]"/>
                                    <xsl:variable name="residence-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., ('wohnung des schülers', 'wohnung des schulers', 'wohnort des schülers'))"/>
                                    <xsl:variable name="father-residence-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., ('wohnung des vaters', 'wohnort des vaters'))"/>
                                    <xsl:variable name="father-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., ('name, stand', 'name und stand'))"/>
                                    <xsl:variable name="education-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., ('schulbildung', 'befähigung', 'befahigung'))"/>
                                    <xsl:variable name="duration-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., 'dauer')"/>
                                    <xsl:variable name="remarks-cell" as="element(tei:cell)?"
                                        select="local:cell-by-header(., 'bemerk')"/>
                                    <xsl:variable name="birth-value" select="normalize-space(string($birth-cell))"/>
                                    <xsl:variable name="birth-year" select="
                                        if ($birth-cell//tei:date/@when) then substring($birth-cell//tei:date/@when[1], 1, 4)
                                        else if (matches($birth-value, '[0-9]{4}')) then replace($birth-value, '^.*?([0-9]{4}).*$', '$1')
                                        else ''"/>
                                    <xsl:variable name="entry-value" select="normalize-space(string($entry-cell))"/>
                                    <xsl:variable name="entry-parts" select="tokenize($entry-value, '\.')"/>
                                    <xsl:variable name="entry-date" select="
                                        if ($entry-cell//tei:date/@when) then string($entry-cell//tei:date/@when[1])
                                        else if (count($entry-parts) = 3 and string-length($entry-parts[3]) = 4)
                                        then $entry-parts[3] || '-' || format-number(xs:integer($entry-parts[2]), '00') || '-' || format-number(xs:integer($entry-parts[1]), '00')
                                        else ''"/>
                                    <xsl:variable name="duration" select="normalize-space(string($duration-cell))"/>
                                    <tr data-birth-year="{$birth-year}" data-entry-date="{$entry-date}"
                                        data-duration="{$duration}">
                                        <td><xsl:value-of select="normalize-space(string(tei:cell[1]))"/></td>
                                        <xsl:for-each select="$columns/local:column">
                                            <xsl:variable name="cell" as="element(tei:cell)?">
                                                <xsl:choose>
                                                    <xsl:when test="@key = 'entry'"><xsl:sequence select="$entry-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'name'"><xsl:sequence select="$student/ancestor::tei:cell[1]"/></xsl:when>
                                                    <xsl:when test="@key = 'faith'"><xsl:sequence select="$faith-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'birth'"><xsl:sequence select="$birth-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'birthplace'"><xsl:sequence select="$birthplace-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'residence'"><xsl:sequence select="$residence-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'father-residence'"><xsl:sequence select="$father-residence-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'father'"><xsl:sequence select="$father-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'education'"><xsl:sequence select="$education-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'duration'"><xsl:sequence select="$duration-cell"/></xsl:when>
                                                    <xsl:when test="@key = 'remarks'"><xsl:sequence select="$remarks-cell"/></xsl:when>
                                                </xsl:choose>
                                            </xsl:variable>
                                            <td>
                                                <xsl:choose>
                                                    <xsl:when test="@key = 'name'">
                                                        <xsl:value-of select="normalize-space(string($student))"/>
                                                    </xsl:when>
                                                    <xsl:otherwise>
                                                        <xsl:value-of select="normalize-space(string($cell))"/>
                                                    </xsl:otherwise>
                                                </xsl:choose>
                                            </td>
                                        </xsl:for-each>
                                        <td>
                                            <a class="student-detail-link"
                                                href="{path:get-relative-path($context, $person-file)}"
                                                title="Mehr Informationen zu {normalize-space(string($student))}"
                                                aria-label="Mehr Informationen zu {normalize-space(string($student))}">↗</a>
                                        </td>
                                    </tr>
                                </xsl:for-each>
                            </tbody>
                        </table>
                    </div>
                </main>
            </xsl:with-param>
            <xsl:with-param name="footer"
                select="html-components:create-footer($context, $img-path, $scripts)"/>
        </xsl:call-template>
        <!-- Create a new subpage for each person -->
        <xsl:for-each select="$persons-list => map:keys()">
            <xsl:call-template name="create-page">
                <xsl:with-param name="context"
                    select="$persons-list => map:get(.) => map:get('file')" as="xs:string"/>
                <xsl:with-param name="data" select="$data" as="map(xs:string, document-node())"/>
                <xsl:with-param name="img-path" select="$img-path" as="xs:string"/>
                <xsl:with-param name="output-dir" select="$output-dir" as="xs:string"/>
                <xsl:with-param name="page" select="$persons-list => map:get(.) => map:get('page')"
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
                    $value//tei:persName/tei:surname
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
    <xsl:template match="xsl:template[@name = 'statistik']" name="statistik">
        <xsl:param name="context" as="xs:string"/>
        <xsl:param name="data" as="map(xs:string, document-node())"/>
        <xsl:param name="img-path" as="xs:string"/>
        <xsl:param name="output-dir" as="xs:string"/>
        <xsl:param name="page" as="element(pages:page)"/>
        <xsl:param name="pages" as="element(pages:pages)"/>
        <xsl:param name="page-title" as="xs:string"/>
        <xsl:param name="stylesheets" as="xs:string"/>
        <xsl:variable name="rows" as="element(tei:row)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:table/tei:row[.//tei:persName[@type = 'student']]
            })"/>
        <xsl:variable name="places" as="element(tei:place)*" select="
            map:for-each($data, function ($_, $value) {
                $value//tei:place[parent::tei:listPlace]
            })"/>
        <xsl:variable name="records">
            <xsl:for-each select="$rows">
                <xsl:variable name="row" select="."/>
                <xsl:variable name="birth-cell" as="element(tei:cell)?"
                    select="(tei:cell[.//tei:date[@type = 'birth']][1], local:cell-by-header(., 'geburts'))[1]"/>
                <xsl:variable name="entry-cell" as="element(tei:cell)?"
                    select="(tei:cell[.//tei:date[@type = 'entry']][1], local:cell-by-header(., ('aufnahme', 'eintritt')))[1]"/>
                <xsl:variable name="education-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('schulbildung', 'befähigung', 'befahigung'))"/>
                <xsl:variable name="father-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('name, stand', 'name und stand'))"/>
                <xsl:variable name="residence-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('wohnung des schülers', 'wohnung des schulers', 'wohnort des schülers'))"/>
                <xsl:variable name="father-residence-cell" as="element(tei:cell)?"
                    select="local:cell-by-header(., ('wohnung des vaters', 'wohnort des vaters'))"/>
                <xsl:choose>
                    <xsl:when test="$page/@key = 'wohnorte'">
                        <xsl:for-each select="($residence-cell, $father-residence-cell)[normalize-space(string(.))]">
                            <xsl:variable name="location-cell" select="."/>
                            <xsl:variable name="place" select="
                                if ($location-cell//tei:placeName/@ref) then $places[@xml:id = substring-after($location-cell//tei:placeName/@ref[1], '#')][tei:geo][1]
                                else $places[tei:geo][lower-case(normalize-space(string(tei:placeName))) = lower-case(normalize-space(string($location-cell)))][1]"/>
                            <xsl:if test="$place">
                                <local:record category="{if ($location-cell is $residence-cell) then 'Wohnort Schüler' else 'Wohnort Vater'}"
                                    value="{normalize-space(string($place/tei:placeName))}"/>
                            </xsl:if>
                        </xsl:for-each>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:variable name="value" select="
                            if ($page/@key = 'geburtsjahre') then
                                (if ($birth-cell//tei:date/@when) then substring($birth-cell//tei:date/@when[1], 1, 4)
                                else if (matches(normalize-space(string($birth-cell)), '[0-9]{4}')) then replace(normalize-space(string($birth-cell)), '^.*?([0-9]{4}).*$', '$1')
                                else '')
                            else if ($page/@key = 'studienverlaeufe') then
                                (if ($entry-cell//tei:date/@when) then substring($entry-cell//tei:date/@when[1], 1, 4)
                                else if (matches(normalize-space(string($entry-cell)), '[0-9]{4}')) then replace(normalize-space(string($entry-cell)), '^.*?([0-9]{4}).*$', '$1')
                                else '')
                            else if ($page/@key = 'vaeterberufe') then normalize-space(string($father-cell))
                            else normalize-space(string($education-cell))"/>
                        <xsl:if test="$value">
                            <local:record category="{if ($page/@key = 'geburtsjahre') then 'Geburtsjahr' else if ($page/@key = 'studienverlaeufe') then 'Eintrittsjahr' else if ($page/@key = 'vaeterberufe') then 'Überlieferte Vaterangabe' else 'Vorbildungsangabe'}"
                                value="{$value}"/>
                        </xsl:if>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:for-each>
        </xsl:variable>
        <xsl:variable name="max-frequency" select="max((1, for $record in $records/local:record return count($records/local:record[@category = $record/@category and @value = $record/@value])))"/>
        <xsl:variable name="stat-content" as="element(html:main)">
            <main class="container">
                <h2><xsl:value-of select="$page/@name"/></h2>
                <p>
                    <xsl:choose>
                        <xsl:when test="$page/@key = 'studienverlaeufe'">Aufnahmejahrgänge nach dem Jahr des Eintritts.</xsl:when>
                        <xsl:when test="$page/@key = 'geburtsjahre'">Verteilung der Schüler nach den überlieferten Geburtsjahren.</xsl:when>
                        <xsl:when test="$page/@key = 'vaeterberufe'">Die Quelle fasst Namen und Stand der Väter häufig in einem Freitextfeld zusammen; die Angaben werden deshalb unverändert als Quellenangaben gezählt.</xsl:when>
                        <xsl:when test="$page/@key = 'vorbildung'">Häufigkeiten der überlieferten schulischen Vorbildungsangaben.</xsl:when>
                        <xsl:otherwise>Überlieferte Schüler- und Väterwohnorte. Unstrukturierte Angaben bleiben im Wortlaut der Quelle.</xsl:otherwise>
                    </xsl:choose>
                </p>
                <p class="result-count"><xsl:value-of select="count($records/local:record)"/> auswertbare Angaben aus <xsl:value-of select="count($rows)"/> Schülerdatensätzen.</p>
                <div class="table-scroll">
                    <table>
                        <thead><tr><th>Angabe</th><th>Häufigkeit</th><th>Visualisierung</th></tr></thead>
                        <tbody>
                            <xsl:for-each-group select="$records/local:record" group-by="@category || '|' || @value">
                                <xsl:sort select="count(current-group())" data-type="number" order="descending"/>
                                <xsl:if test="position() le 30">
                                    <xsl:variable name="frequency" select="count(current-group())"/>
                                    <tr>
                                        <th scope="row">
                                            <small class="stat-category"><xsl:value-of select="current-group()[1]/@category"/></small>
                                            <xsl:value-of select="current-group()[1]/@value"/>
                                        </th>
                                        <td><xsl:value-of select="$frequency"/></td>
                                        <td>
                                            <div class="stat-bar" role="img" aria-label="{$frequency} Vorkommen"
                                                title="{$frequency} Vorkommen">
                                                <span style="width:{max((2, round($frequency div $max-frequency * 100)))}%"/>
                                            </div>
                                        </td>
                                    </tr>
                                </xsl:if>
                            </xsl:for-each-group>
                        </tbody>
                    </table>
                </div>
            </main>
        </xsl:variable>
        <xsl:call-template name="html-components:create-page">
            <xsl:with-param name="page-head" select="html-components:create-head($page-title, $context, $stylesheets)"/>
            <xsl:with-param name="nav" select="html-components:create-header-with-nav($page-title, $output-dir, $context, $pages)"/>
            <xsl:with-param name="content" select="$stat-content"/>
            <xsl:with-param name="footer" select="html-components:create-footer($context, $img-path)"/>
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
