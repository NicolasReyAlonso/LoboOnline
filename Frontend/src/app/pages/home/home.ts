import { ChangeDetectionStrategy, Component, computed, DestroyRef, effect, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import type { PublicRoomSummary } from '@lobo/protocol';
import { AVATAR_NAMES, avatarUrl } from '../../core/avatar';
import { GameService } from '../../core/game.service';
import { roleDescription, roleIcon, roleName, rolesInOrder } from '../../core/roles';
import { activeSeason, seasonLabel } from '../../core/season';
import { loadName, saveName } from '../../core/session';

/** Cada cuánto se vuelve a pedir la lista de partidas mientras se está en la portada. */
const LIST_REFRESH_MS = 5000;

@Component({
  selector: 'app-home',
  imports: [RouterLink],
  templateUrl: './home.html',
  styleUrl: './home.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Home {
  protected readonly game = inject(GameService);
  private readonly router = inject(Router);

  protected readonly name = signal(loadName());
  protected readonly code = signal('');
  protected readonly busy = signal(false);
  protected readonly validName = computed(() => this.name().trim().length > 0);
  /** Crear la sala pública (sale en «Buscar partidas»). */
  protected readonly isPublic = signal(false);

  /** Salas públicas; `null` mientras no se ha podido pedir la lista. */
  protected readonly publicRooms = signal<PublicRoomSummary[] | null>(null);
  protected readonly refreshing = signal(false);
  protected readonly avatarUrl = avatarUrl;
  protected readonly avatarName = AVATAR_NAMES;

  constructor() {
    // Se pide al conectar (y reconectar) y luego cada pocos segundos, mientras se está en la portada.
    effect(() => {
      if (this.game.connection() === 'online') void this.refreshRooms();
    });
    const timer = setInterval(() => {
      if (this.game.connection() === 'online' && !document.hidden) void this.refreshRooms();
    }, LIST_REFRESH_MS);
    inject(DestroyRef).onDestroy(() => clearInterval(timer));
  }

  protected async refreshRooms(): Promise<void> {
    if (this.refreshing()) return;
    this.refreshing.set(true);
    const list = await this.game.listRooms();
    this.refreshing.set(false);
    if (list) this.publicRooms.set(list);
  }

  protected readonly season = computed(() => {
    const season = activeSeason();
    return season ? seasonLabel(season) : null;
  });
  protected readonly roles = computed(() =>
    rolesInOrder().map((role) => ({
      role,
      icon: roleIcon(role),
      name: roleName(role),
      description: roleDescription(role),
    })),
  );

  protected setCode(input: HTMLInputElement): void {
    const clean = input.value.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 5);
    input.value = clean;
    this.code.set(clean);
  }

  protected create(): Promise<void> {
    return this.go(() => this.game.createRoom(this.name().trim(), this.isPublic()));
  }

  protected join(): Promise<void> {
    if (this.code().length !== 5) return Promise.resolve();
    return this.go(() => this.game.joinRoom(this.code(), this.name().trim()));
  }

  protected enterRoom(room: PublicRoomSummary): Promise<void> {
    return this.go(() => this.game.joinRoom(room.code, this.name().trim()));
  }

  private async go(action: () => Promise<string | null>): Promise<void> {
    if (!this.validName() || this.busy()) return;
    this.busy.set(true);
    saveName(this.name().trim());
    const code = await action();
    this.busy.set(false);
    if (code) await this.router.navigate(['/sala', code]);
  }
}
