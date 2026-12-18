import Generic from "@dashkite/generic"
import { ElementHandle } from "puppeteer"
focus = Generic.make
  name: "Mimic.focus"
  default: ( target ) ->
    throw new Error "focus: expected ElementHandle,
      but received [ #{ target?.constructor?.name ? typeof target } ]."

focus.define [ ElementHandle ], ( element ) ->
  element.focus()

focus.define [ Array ], ( elements ) ->
  Promise.all ( elements.map ( element ) -> focus element )

export { focus }
