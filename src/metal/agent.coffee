import Generic from "@dashkite/generic"
import { isPage } from "./predicates"
agent = Generic.make
  name: "Mimic.agent"
  default: ( target, agent ) ->
    throw new Error "agent: expected Page and String,
      but received [ #{ target?.constructor?.name ? typeof target } ]
      and [ #{ agent?.constructor?.name ? typeof agent } ]."

agent.define [ isPage, String ], ( page, agent ) ->
  page.setUserAgent agent

agent.define [ Array, String ], ( items, value ) ->
  Promise.all ( items.map ( item ) -> agent item, value )

export { agent }
