package com.example.nous

import android.util.Base64
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.io.EOFException
import java.io.OutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URI
import java.nio.charset.StandardCharsets
import java.security.SecureRandom
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory
import kotlin.concurrent.thread

/**
 * Cliente WebSocket RFC 6455 leve e sem dependências externas para escuta
 * em segundo plano no Android (suporta `ws://` na rede local e `wss://` via Cloudflare/TLS).
 */
class ClienteWebSocketNativo(
    private val wsUrl: String,
    private val onConectado: () -> Unit = {},
    private val onMensagemTexto: (String) -> Unit,
    private val onDesconectado: (Throwable?) -> Unit,
) {
    @Volatile
    private var ativo = false

    @Volatile
    private var socket: Socket? = null

    @Volatile
    private var threadPing: Thread? = null

    private val lockEnvio = Any()
    private val rng = SecureRandom()

    fun iniciar() {
        if (ativo) return
        ativo = true

        thread(name = "NousWsNativoReader", isDaemon = true) {
            var erroFinal: Throwable? = null
            try {
                val uri = URI(wsUrl)
                val ehTls = uri.scheme.equals("wss", ignoreCase = true)
                val host = uri.host ?: throw IllegalArgumentException("Host inválido: $wsUrl")
                val porta = if (uri.port > 0) uri.port else if (ehTls) 443 else 80
                val caminho = buildString {
                    append(if (uri.rawPath.isNullOrEmpty()) "/" else uri.rawPath)
                    if (!uri.rawQuery.isNullOrEmpty()) {
                        append("?").append(uri.rawQuery)
                    }
                }

                val sock = if (ehTls) {
                    val factory = SSLSocketFactory.getDefault() as SSLSocketFactory
                    val ssl = factory.createSocket() as SSLSocket
                    ssl.connect(InetSocketAddress(host, porta), 10_000)
                    ssl.soTimeout = 45_000
                    ssl.startHandshake()
                    ssl
                } else {
                    Socket().apply {
                        connect(InetSocketAddress(host, porta), 6_000)
                        soTimeout = 45_000
                    }
                }

                if (!ativo) {
                    runCatching { sock.close() }
                    return@thread
                }
                socket = sock

                val input = BufferedInputStream(sock.getInputStream())
                val output = sock.getOutputStream()

                executarHandshake(input, output, host, porta, ehTls, caminho)
                onConectado()

                // Thread de heartbeat Ping a cada 15s para manter NAT/Cloudflare vivos
                threadPing = thread(name = "NousWsNativoPing", isDaemon = true) {
                    while (ativo && socket === sock && !sock.isClosed) {
                        try {
                            Thread.sleep(15_000)
                            if (ativo && socket === sock && !sock.isClosed) {
                                enviarFrame(output, 0x09, ByteArray(0))
                            }
                        } catch (_: InterruptedException) {
                            break
                        } catch (_: Throwable) {
                            break
                        }
                    }
                }

                lerLoopFrames(input, output)
            } catch (t: Throwable) {
                if (ativo) {
                    erroFinal = t
                }
            } finally {
                val estavaAtivo = ativo
                ativo = false
                runCatching { socket?.close() }
                socket = null
                if (estavaAtivo) {
                    onDesconectado(erroFinal)
                }
            }
        }
    }

    fun enviarTexto(texto: String) {
        val sock = socket ?: return
        if (!ativo || sock.isClosed) return
        thread(name = "NousWsNativoSend", isDaemon = true) {
            runCatching {
                enviarFrame(sock.getOutputStream(), 0x01, texto.toByteArray(StandardCharsets.UTF_8))
            }
        }
    }

    fun encerrar() {
        ativo = false
        threadPing?.interrupt()
        threadPing = null
        val sock = socket
        socket = null
        thread(name = "NousWsNativoClose", isDaemon = true) {
            runCatching {
                if (sock != null && !sock.isClosed) {
                    enviarFrame(sock.getOutputStream(), 0x08, ByteArray(0))
                }
            }
            runCatching { sock?.close() }
        }
    }

    private fun executarHandshake(
        input: BufferedInputStream,
        output: OutputStream,
        host: String,
        porta: Int,
        ehTls: Boolean,
        caminho: String,
    ) {
        val chaveBytes = ByteArray(16)
        rng.nextBytes(chaveBytes)
        val chaveB64 = Base64.encodeToString(chaveBytes, Base64.NO_WRAP)
        val hostHeader = if ((ehTls && porta == 443) || (!ehTls && porta == 80)) {
            host
        } else {
            "$host:$porta"
        }

        val req = buildString {
            append("GET ").append(caminho).append(" HTTP/1.1\r\n")
            append("Host: ").append(hostHeader).append("\r\n")
            append("Upgrade: websocket\r\n")
            append("Connection: Upgrade\r\n")
            append("Sec-WebSocket-Key: ").append(chaveB64).append("\r\n")
            append("Sec-WebSocket-Version: 13\r\n")
            append("User-Agent: Nous-Android-Background/1.0\r\n\r\n")
        }
        output.write(req.toByteArray(StandardCharsets.US_ASCII))
        output.flush()

        val cabecalho = lerCabecalhoHttp(input)
        val primeiraLinha = cabecalho.lineSequence().firstOrNull() ?: ""
        if (!primeiraLinha.contains("101")) {
            throw IllegalStateException("Handshake WebSocket recusado: $primeiraLinha")
        }
    }

    private fun lerCabecalhoHttp(input: BufferedInputStream): String {
        val buffer = ByteArrayOutputStream()
        var estado = 0
        while (buffer.size() < 16_384) {
            val b = input.read()
            if (b == -1) throw EOFException("Conexão fechada durante handshake WS")
            buffer.write(b)
            estado = when {
                estado == 0 && b == '\r'.code -> 1
                estado == 1 && b == '\n'.code -> 2
                estado == 2 && b == '\r'.code -> 3
                estado == 3 && b == '\n'.code -> return buffer.toString(StandardCharsets.ISO_8859_1.name())
                b == '\r'.code -> 1
                else -> 0
            }
        }
        throw IllegalStateException("Cabeçalho HTTP do handshake excedeu limite")
    }

    private fun lerLoopFrames(input: BufferedInputStream, output: OutputStream) {
        val fragmentoTexto = ByteArrayOutputStream()
        var emFragmentacaoTexto = false

        while (ativo) {
            val b1 = input.read()
            if (b1 == -1) break
            val b2 = input.read()
            if (b2 == -1) break

            val fin = (b1 and 0x80) != 0
            val opcode = b1 and 0x0F
            val mascarado = (b2 and 0x80) != 0
            var len = (b2 and 0x7F).toLong()

            if (len == 126L) {
                val hi = lerByteObrigatorio(input)
                val lo = lerByteObrigatorio(input)
                len = ((hi shl 8) or lo).toLong()
            } else if (len == 127L) {
                var acc = 0L
                for (i in 0 until 8) {
                    acc = (acc shl 8) or lerByteObrigatorio(input).toLong()
                }
                len = acc
            }

            if (len < 0 || len > 2 * 1024 * 1024) {
                throw IllegalStateException("Frame WebSocket acima do limite seguro: $len")
            }

            val mascara = if (mascarado) lerBytesExatos(input, 4) else null
            val payload = lerBytesExatos(input, len.toInt())
            if (mascara != null) {
                for (i in payload.indices) {
                    payload[i] = (payload[i].toInt() xor mascara[i % 4].toInt()).toByte()
                }
            }

            when (opcode) {
                0x08 -> break // Close
                0x09 -> enviarFrame(output, 0x0A, payload) // Ping -> Pong
                0x0A -> Unit // Pong
                0x01 -> {
                    if (fin) {
                        onMensagemTexto(String(payload, StandardCharsets.UTF_8))
                    } else {
                        fragmentoTexto.reset()
                        fragmentoTexto.write(payload)
                        emFragmentacaoTexto = true
                    }
                }
                0x00 -> {
                    if (emFragmentacaoTexto) {
                        fragmentoTexto.write(payload)
                        if (fin) {
                            emFragmentacaoTexto = false
                            val completo = fragmentoTexto.toByteArray()
                            fragmentoTexto.reset()
                            onMensagemTexto(String(completo, StandardCharsets.UTF_8))
                        }
                    }
                }
            }
        }
    }

    private fun lerByteObrigatorio(input: BufferedInputStream): Int {
        val b = input.read()
        if (b == -1) throw EOFException("Stream WebSocket encerrado inesperadamente")
        return b
    }

    private fun lerBytesExatos(input: BufferedInputStream, tamanho: Int): ByteArray {
        val dados = ByteArray(tamanho)
        var lidos = 0
        while (lidos < tamanho) {
            val n = input.read(dados, lidos, tamanho - lidos)
            if (n == -1) throw EOFException("Stream WebSocket interrompido ao ler payload")
            lidos += n
        }
        return dados
    }

    private fun enviarFrame(output: OutputStream, opcode: Int, payload: ByteArray) {
        synchronized(lockEnvio) {
            val out = ByteArrayOutputStream(payload.size + 14)
            out.write(0x80 or (opcode and 0x0F))

            val len = payload.size
            if (len < 126) {
                out.write(0x80 or len)
            } else if (len <= 65535) {
                out.write(0x80 or 126)
                out.write((len ushr 8) and 0xFF)
                out.write(len and 0xFF)
            } else {
                out.write(0x80 or 127)
                for (shift in 56 downTo 0 step 8) {
                    out.write((len.toLong() ushr shift).toInt() and 0xFF)
                }
            }

            val mascara = ByteArray(4)
            rng.nextBytes(mascara)
            out.write(mascara)

            for (i in payload.indices) {
                out.write(payload[i].toInt() xor mascara[i % 4].toInt())
            }

            output.write(out.toByteArray())
            output.flush()
        }
    }
}
