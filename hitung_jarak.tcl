# Macro Surpac: hitung jarak setiap segment pada layer aktif, lalu export ke Excel atau CSV.
# Buka file STR/DXF di Surpac dulu, baru jalankan macro ini.

namespace eval jarak {
    variable header {Layer String Segment "Jumlah Titik" "Jarak 2D (m)" "Jarak 3D (m)"}
}

# Hasil: daftar {layer string segment jumlah_titik jarak2D jarak3D}
proc jarak::hitung {} {
    global SCL_TRUE
    SclGetActiveViewport viewport
    $viewport SclGetActiveLayer swa
    set layer [$swa SclGetId]
    $swa SclGetStrings semuaString
    set hasil {}
    $semuaString SclIterateFirst iterString
    while {[$iterString SclIterateNext string] == $SCL_TRUE} {
        $string SclIterateFirst iterSegment
        while {[$iterSegment SclIterateNext segment] == $SCL_TRUE} {
            # SclGetId segment mulai dari 0
            lappend hasil [list $layer [$string SclGetId] [expr {[$segment SclGetId] + 1}] \
                [$segment SclCountItems] \
                [format %.3f [$segment SclGetValueByName 2dlength]] \
                [format %.3f [$segment SclGetValueByName 3dlength]]]
        }
    }
    if {![llength $hasil]} { error "layer aktif \"$layer\" tidak berisi string, buka file STR/DXF dulu" }
    return $hasil
}

proc jarak::simpanCsv {baris output} {
    variable header
    set f [open $output w]
    fconfigure $f -encoding utf-8 -translation crlf
    puts -nonewline $f \uFEFF
    foreach b [linsert $baris 0 $header] {
        set kolom {}
        foreach v $b {
            if {[regexp {[",\n]} $v]} { set v "\"[string map {\" \"\"} $v]\"" }
            lappend kolom $v
        }
        puts $f [join $kolom ,]
    }
    close $f
}

proc jarak::crc32 {data} {
    variable tabelCrc
    if {![info exists tabelCrc]} {
        for {set i 0} {$i < 256} {incr i} {
            set c $i
            for {set k 0} {$k < 8} {incr k} {
                set c [expr {$c & 1 ? ($c >> 1) ^ 0xEDB88320 : $c >> 1}]
            }
            lappend tabelCrc $c
        }
    }
    set crc 0xFFFFFFFF
    binary scan $data cu* semuaByte
    foreach b $semuaByte {
        set crc [expr {[lindex $tabelCrc [expr {($crc ^ $b) & 0xFF}]] ^ ($crc >> 8)}]
    }
    return [expr {$crc ^ 0xFFFFFFFF}]
}

# File .xlsx adalah zip berisi XML. Ditulis tanpa kompresi, jadi tidak perlu Excel terpasang.
proc jarak::simpanZip {output isi} {
    set badan ""
    set indeks ""
    foreach {nama teks} $isi {
        set data [encoding convertto utf-8 $teks]
        set n [string length $data]
        # versi 20, flag 0, tanpa kompresi, jam 0, tanggal 1980-01-01 (33)
        set info [binary format sssssiiiss 20 0 0 0 33 [crc32 $data] $n $n [string length $nama] 0]
        append indeks "PK\x01\x02" [binary format s 20] $info \
            [binary format sssii 0 0 0 0 [string length $badan]] $nama
        append badan "PK\x03\x04" $info $nama $data
    }
    set jumlah [expr {[llength $isi] / 2}]
    set f [open $output w]
    fconfigure $f -translation binary
    puts -nonewline $f $badan$indeks
    puts -nonewline $f "PK\x05\x06[binary format ssssiis 0 0 $jumlah $jumlah \
        [string length $indeks] [string length $badan] 0]"
    close $f
}

proc jarak::selTeks {alamat nilai gaya} {
    set nilai [string map {& &amp; < &lt; > &gt;} $nilai]
    return "<c r=\"$alamat\" s=\"$gaya\" t=\"inlineStr\"><is><t>$nilai</t></is></c>"
}

proc jarak::simpanExcel {baris output} {
    variable header
    set x {<?xml version="1.0" encoding="UTF-8" standalone="yes"?>}
    set ns http://schemas.openxmlformats.org
    set main $ns/spreadsheetml/2006/main
    set rel $ns/officeDocument/2006/relationships
    set ct application/vnd.openxmlformats-officedocument.spreadsheetml

    # gaya 0 = biasa, 1 = judul tebal, 2 = angka tiga desimal
    set data "<row r=\"1\">"
    foreach kolom {A B C D E F} h $header { append data [selTeks ${kolom}1 $h 1] }
    append data "</row>"
    set r 1
    foreach b $baris {
        incr r
        append data "<row r=\"$r\">"
        foreach kolom {A B C D E F} gaya {0 0 0 0 2 2} v $b {
            if {$kolom ne "A" && [string is double -strict $v]} {
                append data "<c r=\"$kolom$r\" s=\"$gaya\"><v>$v</v></c>"
            } else {
                append data [selTeks $kolom$r $v 0]
            }
        }
        append data "</row>"
    }

    simpanZip $output [list \
        {[Content_Types].xml} "$x<Types xmlns=\"$ns/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"$ct.sheet.main+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"$ct.styles+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"$ct.worksheet+xml\"/></Types>" \
        _rels/.rels "$x<Relationships xmlns=\"$ns/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"$rel/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>" \
        xl/workbook.xml "$x<workbook xmlns=\"$main\" xmlns:r=\"$rel\"><sheets><sheet name=\"Jarak Segment\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>" \
        xl/_rels/workbook.xml.rels "$x<Relationships xmlns=\"$ns/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"$rel/worksheet\" Target=\"worksheets/sheet1.xml\"/><Relationship Id=\"rId2\" Type=\"$rel/styles\" Target=\"styles.xml\"/></Relationships>" \
        xl/styles.xml "$x<styleSheet xmlns=\"$main\"><numFmts count=\"1\"><numFmt numFmtId=\"164\" formatCode=\"#,##0.000\"/></numFmts><fonts count=\"2\"><font><sz val=\"11\"/><name val=\"Calibri\"/></font><font><b/><sz val=\"11\"/><name val=\"Calibri\"/></font></fonts><fills count=\"2\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill></fills><borders count=\"1\"><border/></borders><cellStyleXfs count=\"1\"><xf/></cellStyleXfs><cellXfs count=\"3\"><xf xfId=\"0\"/><xf xfId=\"0\" fontId=\"1\" applyFont=\"1\"/><xf xfId=\"0\" numFmtId=\"164\" applyNumberFormat=\"1\"/></cellXfs></styleSheet>" \
        xl/worksheets/sheet1.xml "$x<worksheet xmlns=\"$main\"><cols><col min=\"1\" max=\"1\" width=\"36\" customWidth=\"1\"/><col min=\"2\" max=\"6\" width=\"14\" customWidth=\"1\"/></cols><sheetData>$data</sheetData></worksheet>"]
}

proc jarak::jalankan {nama tipe} {
    set baris [hitung]
    regsub -nocase {\.(csv|xlsx)$} [string trim $nama] "" nama
    set output [file normalize $nama.$tipe]
    if {$tipe eq "csv"} { simpanCsv $baris $output } else { simpanExcel $baris $output }
    foreach b $baris {
        lassign $b layer string segment jumlah d2 d3
        puts "$layer  string $string  segment $segment  $jumlah titik  2D $d2 m  3D $d3 m"
    }
    puts "Tersimpan: $output"
}

set jarakForm {
    GuidoForm formJarak {
        -label "Hitung Jarak Segment (layer aktif)"
        -default_buttons
        GuidoField jarakOutput {
            -label "Nama file hasil"
            -width 40
            -format none
            -null false
            -default "hasil_jarak"
        }
        GuidoComboBox jarakTipe {
            -label "Format hasil"
            -width 8
            -value_in xlsx csv
            -null false
            -default xlsx
        }
    }
}

SclCreateGuidoForm jarakHandle $jarakForm {}
$jarakHandle SclRun {}

if {$_status eq "apply"} {
    if {[catch {jarak::jalankan $jarakOutput $jarakTipe} pesan]} {
        puts "GAGAL: $pesan"
    }
} else {
    puts "Macro dibatalkan."
}
