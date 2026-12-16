package com.example.nous

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicInteger

/**
 * Serviço em primeiro plano (`START_STICKY`) que mantém o Nous conectado em segundo plano
 * mesmo após o app ser minimizado ou fechado nos recentes.
 *
 * - Quando o app Flutter está aberto: permanece em vigília passiva (não abre WS duplicado).
 * - Quando o app Flutter é fechado (`onTaskRemoved` ou `ACAO_ATIVAR_ESCUTA`): assume a escuta
 *   do WebSocket (`ws://` local ou `wss://` Cloudflare/Servidor Mãe) e dispara notificações locais.
 */
class ConexaoSegundoPlanoService : Service() {
    companion object {
        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val KEY_WS_URL = "flutter.nous_bg_ws_url"
        private const val KEY_CPF = "flutter.nous_bg_cpf"
        private const val KEY_ROTULO = "flutter.nous_bg_rotulo"
        private const val KEY_ATIVO = "flutter.nous_bg_ativo"

        private const val CHANNEL_SERVICO = "nous_conexao_segundo_plano"
        private const val CHANNEL_EVENTOS = "nous_eventos_tempo_real"
        private const val NOTIFICATION_ID_SERVICO = 9051

        const val ACAO_INICIAR_PASSIVO = "com.example.nous.BG_INICIAR_PASSIVO"
        const val ACAO_ATIVAR_ESCUTA = "com.example.nous.BG_ATIVAR_ESCUTA"
        const val ACAO_PAUSAR_ESCUTA = "com.example.nous.BG_PAUSAR_ESCUTA"
        const val ACAO_PARAR = "com.example.nous.BG_PARAR"

        const val EXTRA_WS_URL = "wsUrl"
        const val EXTRA_CPF = "cpf"
        const val EXTRA_ROTULO = "rotulo"

        @Volatile
        var appFlutterAtivo: Boolean = false
    }

    private val handler = Handler(Looper.getMainLooper())
    private val notifSeq = AtomicInteger(9200)
    private var clienteWs: ClienteWebSocketNativo? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var wsUrlAtual: String = ""
    private var cpfAtual: String = ""
    private var rotuloAtual: String = "Balcão Nous"
    private var modoEscutaAtiva: Boolean = false
    private var tentativasReconexao: Int = 0

    private val runnableReconexao = Runnable {
        if (modoEscutaAtiva && !appFlutterAtivo && wsUrlAtual.isNotEmpty()) {
            conectarWsNativo()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val acao = intent?.action

        if (acao == ACAO_PARAR) {
            limparConfiguracaoPersistida()
            pararTudo()
            stopSelf()
            return START_NOT_STICKY
        }

        // Atualiza dados se vieram via Intent ou recarrega de SharedPreferences (caso relançado pelo SO)
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val urlExtra = intent?.getStringExtra(EXTRA_WS_URL)?.trim()
        val cpfExtra = intent?.getStringExtra(EXTRA_CPF)?.replace(Regex("\\D"), "")
        val rotuloExtra = intent?.getStringExtra(EXTRA_ROTULO)?.trim()

        if (!urlExtra.isNullOrEmpty()) {
            wsUrlAtual = urlExtra
            cpfAtual = cpfExtra ?: ""
            rotuloAtual = if (!rotuloExtra.isNullOrEmpty()) rotuloExtra else "Balcão Nous"
            prefs.edit()
                .putString(KEY_WS_URL, wsUrlAtual)
                .putString(KEY_CPF, cpfAtual)
                .putString(KEY_ROTULO, rotuloAtual)
                .putBoolean(KEY_ATIVO, true)
                .apply()
        } else {
            val estavaAtivo = prefs.getBoolean(KEY_ATIVO, false)
            wsUrlAtual = prefs.getString(KEY_WS_URL, "")?.trim() ?: ""
            cpfAtual = prefs.getString(KEY_CPF, "")?.replace(Regex("\\D"), "") ?: ""
            rotuloAtual = prefs.getString(KEY_ROTULO, "Balcão Nous")?.trim().orEmpty()
                .ifEmpty { "Balcão Nous" }
            if (!estavaAtivo || wsUrlAtual.isEmpty()) {
                stopSelf()
                return START_NOT_STICKY
            }
        }

        criarCanaisNotificacao()
        iniciarForegroundSeguro()
        adquirirLocks()

        when (acao) {
            ACAO_INICIAR_PASSIVO, ACAO_PAUSAR_ESCUTA -> {
                modoEscutaAtiva = false
                encerrarWsNativo()
            }
            ACAO_ATIVAR_ESCUTA -> {
                if (!appFlutterAtivo) {
                    modoEscutaAtiva = true
                    handler.removeCallbacks(runnableReconexao)
                    handler.postDelayed(runnableReconexao, 900)
                }
            }
            else -> {
                // Serviço relançado pelo Android após kill de memória (intent == null)
                if (!appFlutterAtivo) {
                    modoEscutaAtiva = true
                    conectarWsNativo()
                }
            }
        }

        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        appFlutterAtivo = false
        if (wsUrlAtual.isNotEmpty()) {
            modoEscutaAtiva = true
            // Pequeno atraso para o Flutter fechar seu socket antigo antes do nativo assumir o mesmo IP
            handler.removeCallbacks(runnableReconexao)
            handler.postDelayed(runnableReconexao, 900)
        }
    }

    override fun onDestroy() {
        pararTudo()
        super.onDestroy()
    }

    private fun iniciarForegroundSeguro() {
        val notificacao = construirNotificacaoServico()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID_SERVICO,
                notificacao,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(NOTIFICATION_ID_SERVICO, notificacao)
        }
    }

    private fun conectarWsNativo() {
        if (!modoEscutaAtiva || appFlutterAtivo || wsUrlAtual.isEmpty()) return
        encerrarWsNativo()

        clienteWs = ClienteWebSocketNativo(
            wsUrl = wsUrlAtual,
            onConectado = {
                tentativasReconexao = 0
                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val tokenBg = prefs.getString("flutter.nous_bg_token", "")?.trim() ?: ""
                if (tokenBg.isNotEmpty() && cpfAtual.length == 11) {
                    val identBg = JSONObject().apply {
                        put("tipo", "identificacao_bg")
                        put("cpf", cpfAtual)
                        put("token", tokenBg)
                    }.toString()
                    clienteWs?.enviarTexto(identBg)
                }
            },
            onMensagemTexto = { texto ->
                tentativasReconexao = 0
                processarMensagemWs(texto)
            },
            onDesconectado = {
                if (modoEscutaAtiva && !appFlutterAtivo) {
                    tentativasReconexao = (tentativasReconexao + 1).coerceAtMost(6)
                    val baseMs = (2_000L shl (tentativasReconexao - 1)).coerceAtMost(30_000L)
                    val jitterMs = (Math.random() * 1_500.0).toLong()
                    handler.removeCallbacks(runnableReconexao)
                    handler.postDelayed(runnableReconexao, baseMs + jitterMs)
                }
            },
        ).also { it.iniciar() }
    }

    private fun encerrarWsNativo() {
        handler.removeCallbacks(runnableReconexao)
        clienteWs?.encerrar()
        clienteWs = null
    }

    private fun processarMensagemWs(texto: String) {
        try {
            val json = JSONObject(texto)
            val tipo = json.optString("tipo", "")
            when (tipo) {
                "mensagem_chat" -> {
                    val msg = json.optJSONObject("mensagem") ?: return
                    val remetenteCpf = msg.optString("remetenteCpf", "").replace(Regex("\\D"), "")
                    if (cpfAtual.isNotEmpty() && remetenteCpf == cpfAtual) return

                    val identificador = msg.optString("identificador", "")
                    val conversaId = msg.optString("conversaId", "")
                    val chaveDireta = if (conversaId.startsWith("user_")) conversaId else identificador
                    if (chaveDireta.startsWith("user_") && cpfAtual.isNotEmpty()) {
                        if (!chaveDireta.contains(cpfAtual)) return
                    }

                    val autor = msg.optString("remetenteNome", "").ifBlank { "Nova mensagem" }
                    val conteudo = msg.optString("conteudo", "").ifBlank { "Enviou uma mídia" }
                    exibirNotificacaoEvento(
                        titulo = autor,
                        corpo = conteudo,
                        altaPrioridade = true,
                    )
                }
                "chamada_iniciar" -> {
                    val chamada = json.optJSONObject("chamada") ?: return
                    val destId = chamada.optString("destinatarioId", "").replace(Regex("\\D"), "")
                    val participantes = chamada.optJSONArray("participantesIds")
                    var ehParaMim = cpfAtual.isEmpty() || destId == cpfAtual
                    if (!ehParaMim && participantes != null) {
                        for (i in 0 until participantes.length()) {
                            val pCpf = participantes.optString(i, "").replace(Regex("\\D"), "")
                            if (pCpf == cpfAtual) {
                                ehParaMim = true
                                break
                            }
                        }
                    }
                    if (!ehParaMim) return

                    val iniciador = chamada.optString("iniciadorNome", "").ifBlank { "Contato Nous" }
                    val ehVideo = chamada.optString("tipo", "") == "video"
                    exibirNotificacaoEvento(
                        titulo = if (ehVideo) "Chamada de vídeo" else "Chamada de voz",
                        corpo = "$iniciador está ligando para você no Nous",
                        altaPrioridade = true,
                    )
                }
                "pedido_adicionado" -> {
                    val pedido = json.optJSONObject("pedido") ?: return
                    val cliente = pedido.optString("nomeCliente", "").ifBlank { "Cliente" }
                    val numero = pedido.optString("numeroPedido", "")
                    val titulo = if (numero.isNotBlank()) "Novo pedido #$numero" else "Novo pedido recebido"
                    exibirNotificacaoEvento(
                        titulo = titulo,
                        corpo = "Pedido de $cliente aguardando no balcão.",
                        altaPrioridade = true,
                    )
                }
            }
        } catch (_: Throwable) {
        }
    }

    private fun criarCanaisNotificacao() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_SERVICO) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_SERVICO,
                        "Conexão em Segundo Plano",
                        NotificationManager.IMPORTANCE_LOW,
                    ).apply {
                        description = "Mantém o Nous pronto para receber mensagens e chamadas"
                        setShowBadge(false)
                    },
                )
            }
            if (manager.getNotificationChannel(CHANNEL_EVENTOS) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_EVENTOS,
                        "Mensagens, Chamadas e Pedidos",
                        NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "Notificações em tempo real recebidas em segundo plano"
                        enableVibration(true)
                    },
                )
            }
        }
    }

    private fun construirNotificacaoServico(): Notification {
        val intentAbrir = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intentAbrir,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_SERVICO)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Nous conectado em segundo plano")
            .setContentText("Aguardando mensagens e chamadas ($rotuloAtual)")
            .setSmallIcon(R.drawable.ic_notification)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun exibirNotificacaoEvento(
        titulo: String,
        corpo: String,
        altaPrioridade: Boolean,
    ) {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val intentAbrir = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            notifSeq.get(),
            intentAbrir,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_EVENTOS)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notif = builder
            .setContentTitle(titulo)
            .setContentText(corpo)
            .setSmallIcon(R.drawable.ic_notification)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .apply {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O && altaPrioridade) {
                    @Suppress("DEPRECATION")
                    setPriority(Notification.PRIORITY_HIGH)
                }
            }
            .build()

        manager.notify(notifSeq.incrementAndGet(), notif)
    }

    private fun adquirirLocks() {
        try {
            if (wifiLock == null) {
                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                @Suppress("DEPRECATION")
                wifiLock = wm?.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "Nous:BgWifiLock")
                wifiLock?.setReferenceCounted(false)
            }
            if (wifiLock?.isHeld == false) {
                wifiLock?.acquire()
            }
        } catch (_: Throwable) {
        }

        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                wakeLock = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Nous:BgWakeLock")
                wakeLock?.setReferenceCounted(false)
            }
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire(12 * 60 * 60 * 1000L)
            }
        } catch (_: Throwable) {
        }
    }

    private fun liberarLocks() {
        runCatching {
            if (wifiLock?.isHeld == true) wifiLock?.release()
        }
        runCatching {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        }
        wifiLock = null
        wakeLock = null
    }

    private fun limparConfiguracaoPersistida() {
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ATIVO, false)
            .apply()
    }

    private fun pararTudo() {
        modoEscutaAtiva = false
        encerrarWsNativo()
        liberarLocks()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }
}
