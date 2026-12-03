<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://www.w3.org/1999/xhtml"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    xmlns:pages="http://www.dh.uni-wuppertal/ns/schueler/pages"
    xmlns:persons="http://www.dh.uni-wuppertal/ns/schueler/persons"
    xmlns:path="http://www.dh.uni-wuppertal/ns/schueler/path"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:tei="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="#all" version="3.0">

    <xsl:import href="path.xslt"/>


    <xsl:function name="persons:generate-table-entries" as="map(xs:string, map(xs:string, item()))">
        <xsl:param name="persons" as="element(tei:surname)*"/>
        <xsl:param name="outer-file-context" as="xs:string"/>
        <xsl:variable name="dir" select="path:extract-filename-and-dir($outer-file-context)?dir"/>
        <xsl:sequence>
            <xsl:map>
                <xsl:for-each select="$persons">
                    <xsl:variable name="forename" select="string-join(../tei:forename ! normalize-space(.), ' ')"/>
                    <xsl:variable name="surname" select="normalize-space(.)"/>
                    <xsl:variable name="id" select="generate-id(.)"/>
                    <xsl:variable name="local-page" as="element(pages:page)">
                        <page xmlns="http://www.dh.uni-wuppertal/ns/schueler/pages"
                            key="{$id}" name="{$forename} {$surname}" dynamic-view="schueler-details"/>
                    </xsl:variable>
                    <xsl:variable name="file" as="xs:string"
                        select="path:construct-file-name($local-page, $dir) => path:make-absolute() => path:add-file-scheme()"/>
                    <!-- Use an explicit index filename so links also open from file://. -->
                    <xsl:variable name="href" select="path:join((
                        path:get-relative-path($outer-file-context, $file),
                        if ($strip-default-index-name) then $default-index-name else ()
                    ))"/>
                    <xsl:map-entry key="$id">
                        <xsl:map>
                            <xsl:map-entry key="'page'" select="$local-page"/>
                            <xsl:map-entry key="'file'" select="$file"/>
                            <xsl:map-entry key="'row'" select="persons:table-row(., $href)"/>
                        </xsl:map>
                    </xsl:map-entry>
                </xsl:for-each>
            </xsl:map>
        </xsl:sequence>
    </xsl:function>

    <xsl:function name="persons:table-row" as="element()">
        <xsl:param name="surname" as="element(tei:surname)"/>
        <xsl:param name="href" as="xs:string"/>
        <xsl:variable name="name" select="$surname/parent::tei:persName"/>
        <xsl:variable name="forename" select="string-join($name/tei:forename ! normalize-space(.), ' ')"/>
        <xsl:variable name="row" select="$name/ancestor::tei:row[1]"/>
        <xsl:variable name="birth" select="($row//tei:date[@type = 'birth'])[1]"/>
        <xsl:variable name="birth-text" select="normalize-space($birth)"/>
        <xsl:variable name="entries" select="$row//tei:date[@type = 'entry']"/>
        <xsl:variable name="entry-texts" select="distinct-values($entries ! normalize-space(.))[. ne '']"/>
        <xsl:variable name="entry-dates" select="$entries/@when[. castable as xs:date] ! xs:date(.)"/>
        <xsl:variable name="entry-years" select="distinct-values($entry-dates ! year-from-date(.))"/>
        <xsl:variable name="number" select="normalize-space($row/tei:cell[1])"/>

        <!-- Some pages have no birth-place heading. Their student rows contain a single placeName. -->
        <xsl:variable name="place-column" select="($row/parent::tei:table/tei:row/tei:cell[
            starts-with(normalize-space(.), 'Geburtsort')
        ]/@n)[1]"/>
        <xsl:variable name="row-places" select="$row//tei:placeName"/>
        <xsl:variable name="place" select="
            if ($place-column) then ($row/tei:cell[@n = $place-column]//tei:placeName)[1]
            else $row-places[last() = 1]
        "/>
        <xsl:variable name="place-text" select="normalize-space($place)"/>
        <xsl:variable name="place-ref" select="normalize-space($place/@ref)"/>
        <xsl:variable name="index-label" select="normalize-space(
            id(substring-after($place-ref, '#'), $row)[self::tei:place[parent::tei:listPlace]]/tei:placeName[1]
        )"/>
        <xsl:variable name="place-label" select="($index-label[. ne ''], $place-text)[1]"/>

        <tr data-place="{if ($place-text) then ($place-ref[. ne ''], $place-text)[1] else ''}"
            data-place-label="{$place-label}" data-entry-years="{string-join($entry-years, ' ')}">
            <th scope="row"><a href="{$href}"><xsl:value-of select="normalize-space($surname)"/></a></th>
            <td><xsl:value-of select="($forename[. ne ''], '—')[1]"/></td>
            <td data-sort="{$birth/@when[. castable as xs:date]}">
                <xsl:choose>
                    <xsl:when test="$birth/@when castable as xs:date and $birth-text">
                        <time datetime="{$birth/@when}"><xsl:value-of select="$birth-text"/></time>
                    </xsl:when>
                    <xsl:otherwise><xsl:value-of select="($birth-text[. ne ''], '—')[1]"/></xsl:otherwise>
                </xsl:choose>
            </td>
            <td><xsl:value-of select="($place-text[. ne ''], '—')[1]"/></td>
            <td data-sort="{min($entry-dates)}"><xsl:value-of select="(string-join($entry-texts, '; ')[. ne ''], '—')[1]"/></td>
            <td><xsl:value-of select="($number[. ne ''], '—')[1]"/></td>
        </tr>
    </xsl:function>

</xsl:stylesheet>
