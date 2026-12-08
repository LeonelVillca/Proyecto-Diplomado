import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  UpdateDateColumn,
  ManyToOne,
  JoinColumn,
} from 'typeorm';
import { Usuario } from '../usuarios/usuario.entity';
import { Mesa } from '../mesa/mesa.entity';

@Entity('reservas')
export class Reserva {
  @PrimaryGeneratedColumn({ name: 'id_reserva' })
  id: number;

  @ManyToOne(() => Usuario, { onDelete: 'CASCADE', nullable: true })
  @JoinColumn({ name: 'id_usuario' })
  usuario: Usuario | null;

  @ManyToOne(() => Mesa, { onDelete: 'RESTRICT', nullable: false })
  @JoinColumn({ name: 'id_mesa' })
  mesa: Mesa;

  @Column({ type: 'date' })
  fecha: string;

  @Column({ type: 'time' })
  hora: string;

  @Column({ name: 'duracion_minutos', type: 'int', default: 60 })
  duracionMinutos: number;

  @Column({ name: 'numero_personas', type: 'int' })
  numeroPersonas: number;

  @Column({ type: 'varchar', length: 20, default: 'pendiente' })
  estado: string;

  @Column({ type: 'varchar', length: 20, default: 'app' })
  origen: 'app' | 'telefono' | 'whatsapp' | 'presencial';

  @Column({
    name: 'nombre_contacto',
    type: 'varchar',
    length: 150,
    nullable: true,
  })
  nombreContacto: string | null;

  @Column({
    name: 'telefono_contacto',
    type: 'varchar',
    length: 30,
    nullable: true,
  })
  telefonoContacto: string | null;

  @Column({ type: 'varchar', length: 255, nullable: true })
  comentarios: string | null;

  @Column({
    name: 'motivo_cancelacion',
    type: 'varchar',
    length: 255,
    nullable: true,
  })
  motivoCancelacion: string | null;

  @Column({ name: 'fecha_llegada', type: 'timestamptz', nullable: true })
  fechaLlegada: Date | null;

  @Column({ name: 'fecha_confirmacion', type: 'timestamptz', nullable: true })
  fechaConfirmacion: Date | null;

  @Column({ name: 'fecha_cancelacion', type: 'timestamptz', nullable: true })
  fechaCancelacion: Date | null;

  @CreateDateColumn({ name: 'fecha_creacion' })
  fechaCreacion: Date;

  @UpdateDateColumn({ name: 'actualizado_at', type: 'timestamptz' })
  actualizadoAt: Date;
}
