import FS from "fs"
import FSP from "fs/promises"
import Path from "path"
import StreamPromises from "stream/promises"
import Util from "util"
import Generic from "@dashkite/generic"
import { sleep } from "@dashkite/joy/time"
import { isArray, isObject, isString } from "@dashkite/joy/type"
import { isPage } from "./predicates"

formats = [ "webm", "gif", "mp4" ]
sessions = new WeakMap()

typeName = ( value ) ->
  value?.constructor?.name ? typeof value

resolvePage = ( stack ) ->
  if isArray stack
    reversed = [ ...stack ].reverse()
    found = reversed.find isPage
    found ? stack[ stack.length - 1 ]
  else
    stack

validatePath = ( path ) ->
  valid = ( isString path ) && ( path.trim().length > 0 )
  if !valid
    throw new Error "screencast.start:
      options.path must be a non-empty string."
  path

extractExtension = ( path ) ->
  raw = Path.extname ( validatePath path )
  ( raw.slice 1 ).toLowerCase()

resolveFormat = ( options ) ->
  if options.format?
    if !( isString options.format )
      throw new Error "screencast.start: options.format must be a string."
    normalized = options.format.trim().toLowerCase()
    if !( normalized in formats )
      throw new Error "screencast.start:
        unsupported format '#{ options.format }'."
    normalized
  else if options.path?
    ext = extractExtension options.path
    if ext.length == 0
      "webm"
    else if ext in formats
      ext
    else
      throw new Error "screencast.start:
        unsupported file extension '.#{ ext }'."
  else
    "webm"

preparePaths = ( options, format ) ->
  if options.path?
    targetPath = validatePath options.path
    if format == "mp4"
      {
        captureFormat: "webm"
        streamPath: "#{ targetPath }.part.webm"
        targetMp4: targetPath
      }
    else
      { captureFormat: format, streamPath: targetPath, targetMp4: null }
  else
    { captureFormat: format, streamPath: null, targetMp4: null }

openSink = ( streamPath ) ->
  if streamPath?
    await FSP.mkdir ( Path.dirname streamPath ), recursive: true
    writeStream = FS.createWriteStream streamPath
    { writeStream, streamDone: ( StreamPromises.finished writeStream )}
  else
    { writeStream: null, streamDone: null }

cleanupSink = ( writeStream, streamPath ) ->
  if writeStream?
    writeStream.destroy()
  if streamPath?
    await FSP.rm streamPath, force: true
  return

paintFinalFrame = ->
  new Promise ( resolve ) ->
    tick = document.createElement "div"
    tick.style.cssText =
      "position:fixed;right:0;bottom:0;width:1px;height:1px;" +
      "background:rgba(0,0,0,0.01);pointer-events:none;z-index:2147483647"
    document.documentElement?.appendChild tick
    requestAnimationFrame ->
      requestAnimationFrame ->
        tick.remove()
        resolve true

flushFinalFrame = ( page, startedAt, fps ) ->
  frameMs = Math.ceil 1000 / fps
  minElapsed = frameMs + 25
  remaining = minElapsed - ( Date.now() - startedAt )
  if remaining > 0
    await sleep remaining
  try
    await page.evaluate paintFinalFrame
    await sleep 50
  catch
    return

transcodeMp4 = ( ffmpegPath, sourcePath, targetPath ) ->
  { execFile } = await import( "node:child_process" )
  execFileAsync = Util.promisify execFile
  args = [
    "-y"
    "-loglevel", "error"
    "-i", sourcePath
    "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2"
    "-c:v", "libx264"
    "-pix_fmt", "yuv420p"
    "-preset", "fast"
    "-crf", "20"
    "-movflags", "+faststart"
    targetPath
  ]
  await execFileAsync ffmpegPath, args

startPage = ( page, options ) ->
  if sessions.has page
    throw new Error "screencast.start:
      screencast is already active on this Page."
  format = resolveFormat options
  { captureFormat, streamPath, targetMp4 } = preparePaths options, format
  captureOptions = { options..., format: captureFormat }
  delete captureOptions.path
  { writeStream, streamDone } = await openSink streamPath
  try
    recorder = await page.screencast captureOptions
  catch error
    await cleanupSink writeStream, streamPath
    throw error
  if writeStream?
    recorder.pipe writeStream
  sessions.set page, {
    recorder
    streamDone
    streamPath
    targetMp4
    startedAt: Date.now()
    fps: options.fps ? 30
    ffmpegPath: options.ffmpegPath ? "ffmpeg"
  }
  recorder

stopPage = ( page ) ->
  session = sessions.get page
  if !session?
    throw new Error "screencast.stop: no active screencast on this Page."
  sessions.delete page
  await flushFinalFrame page, session.startedAt, session.fps
  await session.recorder.stop()
  if session.streamDone?
    await session.streamDone
  if session.targetMp4?
    try
      await transcodeMp4 session.ffmpegPath,
        session.streamPath,
        session.targetMp4
    finally
      await FSP.rm session.streamPath, force: true
  return

screencast =
  resolvePage: resolvePage

  isActive: ( page ) ->
    ( isPage page ) && ( sessions.has page )

  validateFlow: ( flow ) ->
    if typeof flow != "function"
      throw new Error "screencast.record: expected a combinator function,
        but received [ #{ typeName flow } ]."

  start: Generic.make
    name: "Mimic.screencast.start"
    default: ( target, options ) ->
      throw new Error "screencast.start: expected Page and Object,
        but received [ #{ typeName target } ] and [ #{ typeName options } ]."

  stop: Generic.make
    name: "Mimic.screencast.stop"
    default: ( target ) ->
      throw new Error "screencast.stop: expected Page,
        but received [ #{ typeName target } ]."

screencast.start.define [ isPage, isObject ], startPage
screencast.stop.define [ isPage ], stopPage

export { screencast }
