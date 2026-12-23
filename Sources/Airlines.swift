/// Airlines by the code at the start of the callsign. An airline can have more than one code.
enum Airlines {
    /// Without a number after the code, the callsign is the registration of the aircraft: PTBXY is not Voepass.
    static func name(_ callsign: String) -> String? {
        guard let n = callsign.dropFirst(3).first, n.isNumber else { return nil }
        return names[String(callsign.prefix(3))]
    }

    static let names = [
        // Americas
        "AAL": "American Airlines", "DAL": "Delta", "UAL": "United", "SWA": "Southwest", "JBU": "JetBlue", "ASA": "Alaska Airlines", "HAL": "Hawaiian Airlines",
        "NKS": "Spirit", "FFT": "Frontier", "AAY": "Allegiant", "SCX": "Sun Country", "SKW": "SkyWest", "RPA": "Republic Airways", "ENY": "Envoy Air",
        "EDV": "Endeavor Air", "JIA": "PSA Airlines", "ACA": "Air Canada", "WJA": "WestJet", "TSC": "Air Transat", "POE": "Porter", "JZA": "Jazz",
        "AMX": "Aeroméxico", "VOI": "Volaris", "VIV": "Viva", "CMP": "Copa", "AVA": "Avianca", "TPA": "Avianca Cargo", "DWI": "Arajet",
        "TAM": "LATAM", "LAN": "LATAM", "LPE": "LATAM", "LAP": "LATAM", "ARE": "LATAM", "LTG": "LATAM Cargo", "LCO": "LATAM Cargo", "LAE": "LATAM Cargo",
        "GLO": "Gol", "AZU": "Azul", "ACN": "Azul Conecta", "PTB": "Voepass", "SID": "Sideral", "TTL": "Total", "MWM": "Modern Logistics",
        "ARG": "Aerolíneas Argentinas", "JAT": "JetSMART", "JES": "JetSMART", "SKU": "SKY", "SKX": "SKY", "BOV": "Boliviana de Aviación",
        // Europe
        "BAW": "British Airways", "SHT": "British Airways", "CFE": "British Airways", "VIR": "Virgin Atlantic", "EZY": "easyJet", "EJU": "easyJet", "EZS": "easyJet",
        "RYR": "Ryanair", "RUK": "Ryanair", "WZZ": "Wizz Air", "WUK": "Wizz Air", "WMT": "Wizz Air", "EXS": "Jet2", "TOM": "TUI", "EIN": "Aer Lingus", "LOG": "Loganair",
        "DLH": "Lufthansa", "GEC": "Lufthansa Cargo", "CLH": "Lufthansa CityLine", "EWG": "Eurowings", "CFG": "Condor", "SWR": "Swiss", "EDW": "Edelweiss", "AUA": "Austrian",
        "BEL": "Brussels Airlines", "AFR": "Air France", "HOP": "Air France", "TVF": "Transavia", "TRA": "Transavia", "KLM": "KLM", "KLC": "KLM", "MPH": "Martinair",
        "IBE": "Iberia", "IBS": "Iberia Express", "ANE": "Air Nostrum", "AEA": "Air Europa", "VLG": "Vueling", "LVL": "LEVEL", "TAP": "TAP", "ITY": "ITA Airways",
        "SAS": "SAS", "NOZ": "Norwegian", "NAX": "Norwegian", "FIN": "Finnair", "ICE": "Icelandair", "LOT": "LOT", "CSA": "Czech Airlines", "ROT": "TAROM",
        "AEE": "Aegean", "THY": "Turkish Airlines", "PGT": "Pegasus", "BTI": "airBaltic", "ASL": "Air Serbia",
        // Middle East and Africa
        "UAE": "Emirates", "ETD": "Etihad", "QTR": "Qatar Airways", "FDB": "flydubai", "ABY": "Air Arabia", "SVA": "Saudia", "KNE": "flynas", "GFA": "Gulf Air",
        "OMA": "Oman Air", "KAC": "Kuwait Airways", "RJA": "Royal Jordanian", "MEA": "Middle East Airlines", "ELY": "El Al", "MSR": "EgyptAir",
        "ETH": "Ethiopian", "KQA": "Kenya Airways", "RAM": "Royal Air Maroc", "SAA": "South African Airways", "DTA": "TAAG", "RWD": "RwandAir",
        // Asia and Pacific
        "SIA": "Singapore Airlines", "SQC": "Singapore Airlines", "TGW": "Scoot", "CPA": "Cathay Pacific", "HKE": "HK Express", "CAL": "China Airlines", "EVA": "EVA Air",
        "CCA": "Air China", "CES": "China Eastern", "CSN": "China Southern", "CHH": "Hainan Airlines", "CXA": "XiamenAir", "CSZ": "Shenzhen Airlines", "CQH": "Spring Airlines",
        "ANA": "ANA", "JAL": "Japan Airlines", "SKY": "Skymark", "APJ": "Peach", "JJP": "Jetstar Japan", "KAL": "Korean Air", "AAR": "Asiana", "JJA": "Jeju Air",
        "THA": "Thai Airways", "MAS": "Malaysia Airlines", "AXM": "AirAsia", "GIA": "Garuda Indonesia", "HVN": "Vietnam Airlines", "VJC": "VietJet", "PAL": "Philippine Airlines",
        "CEB": "Cebu Pacific", "AIC": "Air India", "AXB": "Air India Express", "IGO": "IndiGo", "ALK": "SriLankan", "PIA": "PIA",
        "QFA": "Qantas", "JST": "Jetstar", "VOZ": "Virgin Australia", "ANZ": "Air New Zealand",
        // Cargo
        "FDX": "FedEx", "UPS": "UPS", "GTI": "Atlas Air", "CKS": "Kalitta Air", "CLX": "Cargolux", "ICV": "Cargolux Italia", "DHK": "DHL", "BCS": "DHL", "DAE": "DHL", "BOX": "AeroLogic",
        "ABX": "ABX Air", "ATN": "Air Transport International", "NCR": "National Airlines", "CJT": "Cargojet", "NCA": "Nippon Cargo", "MAA": "MasAir", "ABD": "Air Atlanta",
        "ADB": "Antonov Airlines",
        // Private and military
        "VJT": "VistaJet", "NJE": "NetJets", "EJA": "NetJets", "FAB": "Brazilian Air Force", "RCH": "US Air Force", "RRR": "Royal Air Force",
    ]
}
