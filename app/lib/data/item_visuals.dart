import 'package:flutter/painting.dart';
import 'models.dart';

/// Metadados visuais e mecânicos de um encantamento/modificador do NoteQuest.
class EnchantmentVisual {
  final String badge;
  final Color glowColor;
  final String effectText;
  final bool isCursed;

  const EnchantmentVisual({
    required this.badge,
    required this.glowColor,
    required this.effectText,
    this.isCursed = false,
  });
}

/// Resolve sprites 16x16 ÚNICOS para cada arma, peça de armadura e item do NoteQuest,
/// além de detectar encantamentos/modificadores com cor de aura e descrição mecânica.
class ItemVisuals {
  /// Retorna o caminho relativo a `assets/images/` (para Flame) ou completo (com `withPrefix: true`).
  static String weaponAsset(String name, {bool withPrefix = true}) {
    final n = name.toLowerCase();
    String file;
    if (n.contains('rapieira')) {
      file = 'ui/equip_rapier.png';
    } else if (n.contains('adaga') || n.contains('faca') || n.contains('kukri')) {
      file = 'ui/equip_dagger.png';
    } else if (n.contains('montante') || n.contains('grande espada')) {
      file = 'ui/equip_greatsword.png';
    } else if (n.contains('espada longa')) {
      file = 'ui/equip_longsword.png';
    } else if (n.contains('espada curta')) {
      file = 'ui/equip_shortsword.png';
    } else if (n.contains('espada')) {
      file = 'ui/equip_sword.png';
    } else if (n.contains('machadão') || n.contains('machado pesado') || n.contains('batalha')) {
      file = 'ui/equip_greataxe.png';
    } else if (n.contains('machado')) {
      file = 'ui/equip_axe.png';
    } else if (n.contains('martelo') || n.contains('marreta')) {
      file = 'ui/equip_hammer.png';
    } else if (n.contains('maça')) {
      file = 'ui/equip_mace.png';
    } else if (n.contains('alabarda') || n.contains('glaive') || n.contains('lança longa') || n.contains('tridente')) {
      file = 'ui/equip_glaive.png';
    } else if (n.contains('lança') || n.contains('espeto') || n.contains('remo')) {
      file = 'ui/equip_spear.png';
    } else if (n.contains('chicote')) {
      file = 'ui/equip_whip.png';
    } else if (n.contains('cimitarra') || n.contains('sabre') || n.contains('kopesh') || n.contains('facão') || n.contains('gládio')) {
      file = 'ui/equip_scimitar.png';
    } else if (n.contains('garra') || n.contains('katar')) {
      file = 'ui/equip_claw.png';
    } else if (n.contains('foice') || n.contains('gadanha')) {
      file = 'ui/equip_scythe.png';
    } else if (n.contains('cajado') || n.contains('cetro')) {
      file = 'ui/equip_staff.png';
    } else if (n.contains('picareta')) {
      file = 'ui/equip_pickaxe.png';
    } else if (n.contains('pá')) {
      file = 'ui/equip_shovel.png';
    } else if (n.contains('cutelo') || n.contains('serrote')) {
      file = 'ui/equip_cleaver.png';
    } else if (n.contains('castiçal')) {
      file = 'ui/equip_candlestick.png';
    } else if (n.contains('panela')) {
      file = 'ui/equip_pan.png';
    } else if (n.contains('pau') || n.contains('clava') || n.contains('porrete') || n.contains('cano') || n.contains('fêmur')) {
      file = 'ui/equip_club.png';
    } else {
      file = 'ui/equip_sword.png';
    }
    return withPrefix ? 'assets/images/$file' : file;
  }

  static String armorAsset(String slot, String name, {bool withPrefix = true}) {
    final s = slot.toLowerCase();
    final n = name.toLowerCase();
    String file;
    if (s == 'elmo' || n.contains('elmo') || n.contains('capacete') || n.contains('máscara') || n.contains('chapéu') || n.contains('coroa')) {
      file = 'ui/equip_helmet.png';
    } else if (s == 'peitoral' || n.contains('peitoral') || n.contains('capa')) {
      file = 'ui/equip_chestplate.png';
    } else if (s == 'ombreiras' || n.contains('ombreira')) {
      file = 'ui/equip_pauldrons.png';
    } else if (s == 'braceletes' || n.contains('bracelete')) {
      file = 'ui/equip_bracers.png';
    } else if (s == 'botas' || n.contains('bota') || n.contains('sandália')) {
      file = 'ui/equip_boots.png';
    } else {
      file = 'ui/equip_ring.png';
    }
    return withPrefix ? 'assets/images/$file' : file;
  }

  static String itemAsset(BackpackItem item, {bool withPrefix = true}) {
    if (item.weapon != null || item.kind == 'weapon') {
      return weaponAsset(item.weapon?.name ?? item.name, withPrefix: withPrefix);
    }
    if (item.armor != null || item.kind == 'armor') {
      return armorAsset(
        item.armor?.slot ?? ArmorDef.inferArmorSlot(item.name),
        item.armor?.name ?? item.name,
        withPrefix: withPrefix,
      );
    }
    final n = item.name.toLowerCase();
    String file;
    if (n.contains('lamparina')) {
      file = 'ui/item_lantern.png';
    } else if (n.contains('chave')) {
      file = 'ui/item_master_key.png';
    } else if (n.contains('coroa')) {
      file = 'ui/item_crown.png';
    } else if (n.contains('fúria')) {
      file = 'ui/item_elixir_fury.png';
    } else if (n.contains('sorte')) {
      file = 'ui/item_elixir_luck.png';
    } else if (n.contains('jóia') || n.contains('safira') || n.contains('rubi')) {
      file = 'ui/item_gem.png';
    } else if (item.kind == 'provision') {
      file = 'ui/item_provision.png';
    } else if (item.kind == 'potion_hp' || item.kind == 'potion_mana') {
      file = 'ui/item_potion.png';
    } else if (item.kind == 'scroll') {
      file = 'ui/item_scroll.png';
    } else {
      file = 'ui/item_coin.png';
    }
    return withPrefix ? 'assets/images/$file' : file;
  }

  /// Detecta encantamento/modificador mecânico no nome ou descrição do equipamento.
  static EnchantmentVisual? detectEnchantment(String name, [String? description]) {
    final text = '$name ${description ?? ""}'.toLowerCase();

    if (text.contains('vorpal')) {
      return const EnchantmentVisual(
        badge: 'VORPAL',
        glowColor: Color(0xFF00E5FF),
        effectText: 'Modificador Vorpal: ao tirar 6 no dado de ataque, mata o inimigo instantaneamente!',
      );
    }
    if (text.contains('vampíric')) {
      return const EnchantmentVisual(
        badge: 'VAMPÍRICA',
        glowColor: Color(0xFFFF1744),
        effectText: 'Modificador Vampírica: recupera +1 PV a cada ataque bem-sucedido.',
      );
    }
    if (text.contains('destruição')) {
      return const EnchantmentVisual(
        badge: 'DESTRUIÇÃO',
        glowColor: Color(0xFFFF9100),
        effectText: 'Modificador da Destruição: causa +2 de dano fixo em todos os ataques.',
      );
    }
    if (text.contains('matador de dragões')) {
      return const EnchantmentVisual(
        badge: 'DRAGÕES',
        glowColor: Color(0xFFFF6D00),
        effectText: 'Modificador Matador de Dragões: causa o dobro de dano contra Dragões.',
      );
    }
    if (text.contains('do dragão')) {
      return const EnchantmentVisual(
        badge: 'DRAGÃO',
        glowColor: Color(0xFFFF6D00),
        effectText: 'Modificador do Dragão: ignora o efeito especial Fogo dos inimigos.',
      );
    }
    if (text.contains('da guerra')) {
      return const EnchantmentVisual(
        badge: 'GUERRA',
        glowColor: Color(0xFFFFC400),
        effectText: 'Modificador da Guerra: causa +2 de dano contra Anjos.',
      );
    }
    if (text.contains('cósmica')) {
      return const EnchantmentVisual(
        badge: 'CÓSMICA',
        glowColor: Color(0xFFD500F9),
        effectText: 'Modificador Cósmica: se cair 1 no dado de ataque, abre um Portal.',
      );
    }
    if (text.contains('último suspiro')) {
      return const EnchantmentVisual(
        badge: 'SUSPIRO',
        glowColor: Color(0xFFFF4081),
        effectText: 'Modificador do Último Suspiro: causa +4 de dano quando você está com 1 PV.',
      );
    }
    if (text.contains('remo do barqueiro')) {
      return const EnchantmentVisual(
        badge: 'ETÉREO',
        glowColor: Color(0xFF40C4FF),
        effectText: 'Modificador Etéreo: ignora completamente a imunidade Intangível.',
      );
    }
    if (text.contains('dos deuses')) {
      return const EnchantmentVisual(
        badge: 'DIVINO',
        glowColor: Color(0xFFFFEA00),
        effectText: 'Modificador dos Deuses: imunidade total contra Morte Súbita.',
      );
    }
    if (text.contains('rainha aranha')) {
      return const EnchantmentVisual(
        badge: 'ANTI-PARALISIA',
        glowColor: Color(0xFF76FF03),
        effectText: 'Modificador da Rainha Aranha: ignora o efeito Paralisar.',
      );
    }
    if (text.contains('da força')) {
      return const EnchantmentVisual(
        badge: 'FORÇA',
        glowColor: Color(0xFFFFAB40),
        effectText: 'Modificador da Força: concede +1 de dano permanente em todos os ataques.',
      );
    }
    if (text.contains('leprechaun')) {
      return const EnchantmentVisual(
        badge: 'SORTE',
        glowColor: Color(0xFF00E676),
        effectText: 'Modificador do Leprechaun: dobra todas as moedas encontradas em baús.',
      );
    }
    if (text.contains('maldição') || text.contains('tétano') || text.contains('azar') || text.contains('de ossos') || text.contains('goblinóide')) {
      return const EnchantmentVisual(
        badge: 'MALDIÇÃO',
        glowColor: Color(0xFFAA00FF),
        effectText: 'Item Amaldiçoado: impõe penalidade enquanto equipado (pode ser purificado na cidade).',
        isCursed: true,
      );
    }
    if (text.contains('centurião') || text.contains('do conde') || text.contains('dos anjos') || text.contains('élfica') || text.contains('demônio infernal') || text.contains('guarda especial')) {
      return const EnchantmentVisual(
        badge: 'ENCANTADO',
        glowColor: Color(0xFF448AFF),
        effectText: 'Armadura Encantada: bônus mágico permanente de PV/proteção.',
      );
    }
    return null;
  }
}
