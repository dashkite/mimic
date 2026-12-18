import puppeteer from "puppeteer"

browser = -> [ await puppeteer.launch() ]

browser.with = ( options ) -> -> [ await puppeteer.launch options ]

export { browser }
